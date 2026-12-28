/*
 * AvianCare - ESP32E Smart Coop Firmware (Wi-Fi + Firebase Realtime Database)
 * Board in Arduino IDE: ESP32 Dev Module
 *
 * Current Hardware (USB 5V safe while waiting for 12V Adapter & MQ-137):
 *  - DHT22 (3-pin)          -> DATA: GPIO 5  (VCC: 3.3V, GND: GND)
 *  - HC-SR04 #1 (Feed)      -> TRIG: GPIO 18, ECHO: GPIO 19 (VCC: 5V)
 *  - HC-SR04 #2 (Water)     -> TRIG: GPIO 21, ECHO: GPIO 22 (VCC: 5V)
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

#define FEED_TRIG_PIN 18
#define FEED_ECHO_PIN 19

#define WATER_TRIG_PIN 21
#define WATER_ECHO_PIN 22

#define RELAY_PUMP_PIN 26
#define RELAY_FAN_PIN 27

// Most 5V relay modules are Active-LOW (LOW = Relay ON, HIGH = Relay OFF).
// Change to false if your relay turns ON with HIGH.
const bool RELAY_ACTIVE_LOW = true;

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
const float WATER_REFILL_PCT = 25.0; // Auto-refill pump ON when water <= 25%
const float WATER_STOP_PCT = 80.0;   // Auto-refill pump OFF when water >= 80%

const unsigned long SEND_INTERVAL_MS = 3000;

DHT dht(DHTPIN, DHTTYPE);
unsigned long lastSendMs = 0;
bool pumpState = false;
bool fanState = false;

void setRelay(int pin, bool turnOn) {
  if (RELAY_ACTIVE_LOW) {
    digitalWrite(pin, turnOn ? LOW : HIGH);
  } else {
    digitalWrite(pin, turnOn ? HIGH : LOW);
  }
}

float measureDistanceCm(int trigPin, int echoPin) {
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
    connectWifi();
    if (WiFi.status() != WL_CONNECTED)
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

  HTTPClient http;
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
  float feedCm = measureDistanceCm(FEED_TRIG_PIN, FEED_ECHO_PIN);
  float feedPct = distanceToPercent(feedCm, FEED_EMPTY_CM, FEED_FULL_CM);
  bool feedOk = (feedPct >= 0.0f);

  float waterCm = measureDistanceCm(WATER_TRIG_PIN, WATER_ECHO_PIN);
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
  if (tempOk) {
    fanState = (temp > TEMP_FAN_ON_C);
    setRelay(RELAY_FAN_PIN, fanState);
  }

  if (waterOk) {
    if (waterPct <= WATER_REFILL_PCT) {
      pumpState = true;
    } else if (waterPct >= WATER_STOP_PCT) {
      pumpState = false;
    }
    setRelay(RELAY_PUMP_PIN, pumpState);
  }

  // 5. Serial Debug
  Serial.printf("DHT22[%s]: %.1fC %.1f%% | Feed[%s]: %.0f%% (%.1fcm) | "
                "Water[%s]: %.0f%% (%.1fcm) | Pump:%s Fan:%s\n",
                tempOk ? "OK" : "ERR", tempOk ? temp : 0, tempOk ? hum : 0,
                feedOk ? "OK" : "ERR", feedOk ? feedPct : 0, feedCm,
                waterOk ? "OK" : "ERR", waterOk ? waterPct : 0, waterCm,
                pumpState ? "ON" : "OFF", fanState ? "ON" : "OFF");

  // 6. Push to Firebase Realtime Database
  sendToFirebase(temp, hum, tempOk, feedPct, feedOk, waterPct, waterOk,
                 ammoniaPpm, ammoniaOk);
}
