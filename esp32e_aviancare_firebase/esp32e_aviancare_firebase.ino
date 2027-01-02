/*
 * AvianCare - ESP32E Smart Coop Firmware (Wi-Fi + Firebase Realtime Database)
 * Board in Arduino IDE: ESP32 Dev Module
 *
 * Current Hardware (USB 5V safe while waiting for 12V Adapter & MQ-137):
 *  - DHT22 (3-pin)          -> DATA: GPIO 5  (VCC: 3.3V, GND: GND)
 *  - HC-SR04 #1 (Feed)      -> TRIG: GPIO 23, ECHO: GPIO 22 (VCC: 5V)
 *  - HC-SR04 #2 (Water)     -> TRIG: GPIO 32, ECHO: GPIO 33 (VCC: 5V)
 *  - 2-Ch 5V Relay          -> IN1 (Pump): GPIO 26, IN2 (Fan): GPIO 27 (VCC:
 * 5V)
 *  - MQ-137 Ammonia Sensor  -> Set HAS_MQ137 true once sensor + divider are
 * wired
 *
 * Required Libraries (Library Manager):
 *  - DHT sensor library (by Adafruit)
 *  - Adafruit Unified Sensor
 *  (WiFi, WiFiClientSecure, HTTPClient are built into ESP32 Arduino Core!)
 */

#include <DHT.h>
#include <HTTPClient.h>
#include <WiFi.h>
#include <WiFiClientSecure.h>

// ===================== 1. WI-FI & FIREBASE CONFIG =====================
// Copy secrets.example.h to secrets.h and fill in your own values.
// secrets.h is ignored by git, so it is never published.
#include "secrets.h"

// ===================== 2. PIN DEFINITIONS =====================
#define DHTPIN 5
#define DHTTYPE DHT22

#define FEED_TRIG_PIN 23
#define FEED_ECHO_PIN 22

#define WATER_TRIG_PIN 32
#define WATER_ECHO_PIN 33

#define RELAY_PUMP_PIN 26
#define RELAY_FAN_PIN 27

// Must match jumpers S1 and S2 on the relay board: High = false, Low = true.
// High keeps the pump off while the ESP32 starts.
const bool RELAY_ACTIVE_LOW = false;

// Set to true once you wire MQ-137 with voltage divider to GPIO 34
const bool HAS_MQ137 = false;
#define MQ137_PIN 34

// ===================== 3. THRESHOLDS & CALIBRATION =====================
// Adjust container heights (cm) to match your actual feed & water containers
const float FEED_EMPTY_CM =
    22.0;                       // Distance from sensor when container is empty
const float FEED_FULL_CM = 4.0; // Distance from sensor when container is full

const float WATER_EMPTY_CM = 20.0; // Distance from sensor when tank is empty
const float WATER_FULL_CM = 4.0;   // Distance from sensor when tank is full

const float TEMP_FAN_ON_C = 30.0; // SRS threshold: activate cooling fan > 30°C
// The fan also clears the air when ammonia is high. It keeps running until the
// reading is below the OFF value, so it does not switch on and off at the limit.
const float AMMONIA_FAN_ON_PPM = 15.0;
const float AMMONIA_FAN_OFF_PPM = 14.0;
const float WATER_REFILL_PCT = 25.0; // Auto-refill pump ON when water <= 25%
const float WATER_STOP_PCT = 80.0;   // Auto-refill pump OFF when water >= 80%

// Pump safety: longest time one refill may run. If the tank is still not full,
// the pump is locked until the water recovers or the ESP32 is restarted.
const unsigned long PUMP_MAX_RUN_MS = 120000;

// Distance filter: the median of several pings, so one bad echo is ignored.
const int PING_COUNT = 7;
const int PING_MIN_VALID = 4;
const float SENSOR_MIN_CM = 2.0;
const float BEYOND_EMPTY_CM = 5.0; // Further than empty + this is a false echo

const unsigned long SEND_INTERVAL_MS = 3000;
const unsigned long WIFI_RETRY_MS = 20000;

DHT dht(DHTPIN, DHTTYPE);
unsigned long lastSendMs = 0;
bool pumpState = false;
bool fanState = false;
bool heatHigh = false;
bool ammoniaHigh = false;
bool refillWanted = false;
bool pumpLocked = false;
unsigned long pumpRunMs = 0;
unsigned long lastPumpCheckMs = 0;
unsigned long lastWifiTryMs = 0;

void setRelay(int pin, bool turnOn) {
  if (RELAY_ACTIVE_LOW) {
    digitalWrite(pin, turnOn ? LOW : HIGH);
  } else {
    digitalWrite(pin, turnOn ? HIGH : LOW);
  }
}

float pingCm(int trigPin, int echoPin) {
  digitalWrite(trigPin, LOW);
  delayMicroseconds(2);
  digitalWrite(trigPin, HIGH);
  delayMicroseconds(10);
  digitalWrite(trigPin, LOW);

  long duration = pulseIn(echoPin, HIGH, 30000); // 30ms timeout (~5m)
  if (duration == 0)
    return -1.0; // Sensor timeout / unplugged
  return (duration * 0.0343f) / 2.0f;
}

// Returns the median distance, or -1 when most pings are missing or impossible
// for this container.
float measureDistanceCm(int trigPin, int echoPin, float emptyCm) {
  float valid[PING_COUNT];
  int count = 0;
  for (int i = 0; i < PING_COUNT; i++) {
    float cm = pingCm(trigPin, echoPin);
    if (cm >= SENSOR_MIN_CM && cm <= emptyCm + BEYOND_EMPTY_CM) {
      int j = count++;
      while (j > 0 && valid[j - 1] > cm) {
        valid[j] = valid[j - 1];
        j--;
      }
      valid[j] = cm;
    }
    delay(50); // Let old echoes fade before the next ping
  }
  if (count < PING_MIN_VALID)
    return -1.0;
  return valid[count / 2];
}

float distanceToPercent(float cm, float emptyCm, float fullCm) {
  if (cm < 0)
    return -1.0;
  float pct = ((emptyCm - cm) / (emptyCm - fullCm)) * 100.0f;
  if (pct < 0.0f)
    pct = 0.0f;
  if (pct > 100.0f)
    pct = 100.0f;
  return pct;
}

void connectWifi() {
  if (WiFi.status() == WL_CONNECTED)
    return;

  Serial.print("Connecting to Wi-Fi: ");
  Serial.println(WIFI_SSID);
  WiFi.mode(WIFI_STA);
  WiFi.begin(WIFI_SSID, WIFI_PASSWORD);

  unsigned long start = millis();
  while (WiFi.status() != WL_CONNECTED && millis() - start < 15000) {
    delay(500);
    Serial.print(".");
  }
  Serial.println();

  if (WiFi.status() == WL_CONNECTED) {
    Serial.print("Wi-Fi Connected! IP: ");
    Serial.println(WiFi.localIP());
  } else {
    Serial.println("Wi-Fi connection timeout. Will retry...");
  }
}

void sendToFirebase(float temp, float hum, bool tempOk, float feedPct,
                    bool feedOk, float waterPct, bool waterOk, float ammoniaPpm,
                    bool ammoniaOk) {
  if (WiFi.status() != WL_CONNECTED) {
    // Do not wait here: the pump must stay under control while offline.
    if (millis() - lastWifiTryMs >= WIFI_RETRY_MS) {
      lastWifiTryMs = millis();
      Serial.println("Wi-Fi lost. Reconnecting...");
      WiFi.reconnect();
    }
    return;
  }

  String baseUrl = String(FIREBASE_DB_URL);
  while (baseUrl.endsWith("/")) {
    baseUrl.remove(baseUrl.length() - 1);
  }
  String url = baseUrl + "/coops/coop1/current.json";
  if (strlen(FIREBASE_AUTH) > 0) {
    url += "?auth=" + String(FIREBASE_AUTH);
  }

  WiFiClientSecure client;
  client.setInsecure(); // Skip root CA check for easy FYP setup
  client.setHandshakeTimeout(5); // seconds

  HTTPClient http;
  http.setConnectTimeout(4000);
  http.setTimeout(4000);
  if (!http.begin(client, url)) {
    Serial.println("HTTP begin failed");
    return;
  }
  http.addHeader("Content-Type", "application/json");

  char json[320];
  snprintf(json, sizeof(json),
           "{\"temperature\":%.1f,\"humidity\":%.1f,\"tempOk\":%s,"
           "\"feedLevel\":%.0f,\"feedOk\":%s,"
           "\"waterLevel\":%.0f,\"waterOk\":%s,"
           "\"ammoniaLevel\":%.1f,\"ammoniaOk\":%s,"
           "\"fanOn\":%s,\"pumpOn\":%s,\"uptimeSec\":%lu}",
           tempOk ? temp : 0.0f, tempOk ? hum : 0.0f, tempOk ? "true" : "false",
           feedOk ? feedPct : 0.0f, feedOk ? "true" : "false",
           waterOk ? waterPct : 0.0f, waterOk ? "true" : "false",
           ammoniaOk ? ammoniaPpm : 0.0f, ammoniaOk ? "true" : "false",
           fanState ? "true" : "false", pumpState ? "true" : "false",
           millis() / 1000UL);

  int code = http.PUT(json);
  if (code > 0) {
    Serial.printf("Firebase PUT (%d): %s\n", code, json);
  } else {
    Serial.printf("Firebase PUT failed: %s\n",
                  http.errorToString(code).c_str());
  }
  http.end();
}

// Refills from WATER_REFILL_PCT up to WATER_STOP_PCT. The pump never runs
// without a valid water reading or for longer than PUMP_MAX_RUN_MS.
void updatePump(bool waterOk, float waterPct) {
  unsigned long now = millis();
  if (pumpState)
    pumpRunMs += now - lastPumpCheckMs;
  lastPumpCheckMs = now;

  if (waterOk) {
    if (waterPct >= WATER_STOP_PCT) {
      refillWanted = false;
      pumpLocked = false;
      pumpRunMs = 0;
    } else if (waterPct <= WATER_REFILL_PCT) {
      refillWanted = true;
    }
  }
  if (pumpRunMs >= PUMP_MAX_RUN_MS && !pumpLocked) {
    pumpLocked = true;
    Serial.println("PUMP LOCKED: tank not full in time. Check water supply, "
                   "hose and sensor, then restart the ESP32.");
  }
  pumpState = refillWanted && waterOk && !pumpLocked;
  setRelay(RELAY_PUMP_PIN, pumpState);
}

// Runs the fan while the coop is too hot or ammonia is high. A failed sensor
// keeps its last decision, so the fan does not stop on one bad reading.
void updateFan(bool tempOk, float temp, bool ammoniaOk, float ammoniaPpm) {
  if (tempOk)
    heatHigh = temp > TEMP_FAN_ON_C;
  if (ammoniaOk) {
    if (ammoniaPpm >= AMMONIA_FAN_ON_PPM) {
      ammoniaHigh = true;
    } else if (ammoniaPpm < AMMONIA_FAN_OFF_PPM) {
      ammoniaHigh = false;
    }
  }
  fanState = heatHigh || ammoniaHigh;
  setRelay(RELAY_FAN_PIN, fanState);
}

void setup() {
  Serial.begin(115200);
  delay(1000);
  Serial.println("=== AvianCare ESP32E (Wi-Fi + Firebase) ===");

  pinMode(FEED_TRIG_PIN, OUTPUT);
  pinMode(FEED_ECHO_PIN, INPUT);
  pinMode(WATER_TRIG_PIN, OUTPUT);
  pinMode(WATER_ECHO_PIN, INPUT);

  pinMode(RELAY_PUMP_PIN, OUTPUT);
  pinMode(RELAY_FAN_PIN, OUTPUT);
  setRelay(RELAY_PUMP_PIN, false);
  setRelay(RELAY_FAN_PIN, false);

  dht.begin();
  connectWifi();
}

void loop() {
  if (millis() - lastSendMs < SEND_INTERVAL_MS)
    return;
  lastSendMs = millis();

  // 1. Read DHT22
  float hum = dht.readHumidity();
  float temp = dht.readTemperature();
  bool tempOk = !(isnan(hum) || isnan(temp));

  // 2. Read HC-SR04 Feed & Water levels
  float feedCm = measureDistanceCm(FEED_TRIG_PIN, FEED_ECHO_PIN, FEED_EMPTY_CM);
  float feedPct = distanceToPercent(feedCm, FEED_EMPTY_CM, FEED_FULL_CM);
  bool feedOk = (feedPct >= 0.0f);

  float waterCm = measureDistanceCm(WATER_TRIG_PIN, WATER_ECHO_PIN, WATER_EMPTY_CM);
  float waterPct = distanceToPercent(waterCm, WATER_EMPTY_CM, WATER_FULL_CM);
  bool waterOk = (waterPct >= 0.0f);

  // 3. Read MQ-137 (if connected)
  float ammoniaPpm = 0.0f;
  bool ammoniaOk = HAS_MQ137;
  if (HAS_MQ137) {
    int rawAdc = analogRead(MQ137_PIN);
    ammoniaPpm = (rawAdc / 4095.0f) * 35.0f; // Basic scaling; calibrate later
  }

  // 4. Automatic Actuators (Safe on USB 5V: Relay clicks & LED indicates state)
  updateFan(tempOk, temp, ammoniaOk, ammoniaPpm);
  updatePump(waterOk, waterPct);

  // 5. Serial Debug
  Serial.printf("DHT22[%s]: %.1fC %.1f%% | Feed[%s]: %.0f%% (%.1fcm) | "
                "Water[%s]: %.0f%% (%.1fcm) | Pump:%s Fan:%s\n",
                tempOk ? "OK" : "ERR", tempOk ? temp : 0, tempOk ? hum : 0,
                feedOk ? "OK" : "ERR", feedOk ? feedPct : 0, feedCm,
                waterOk ? "OK" : "ERR", waterOk ? waterPct : 0, waterCm,
                pumpLocked ? "LOCKED" : pumpState ? "ON" : "OFF",
                fanState ? "ON" : "OFF");

  // 6. Push to Firebase Realtime Database
  sendToFirebase(temp, hum, tempOk, feedPct, feedOk, waterPct, waterOk,
                 ammoniaPpm, ammoniaOk);
}
