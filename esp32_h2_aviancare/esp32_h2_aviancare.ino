#include <DHT.h>
#include <DHT_U.h>
#include <Adafruit_Sensor.h>
#include <BLEDevice.h>
#include <BLEServer.h>
#include <BLEUtils.h>
#include <BLE2902.h>

#define DHTPIN 5       // Pin data DHT22 disambung ke GPIO 5
#define DHTTYPE DHT22  // Jenis sensor DHT22

#define SERVICE_UUID        "4fafc201-1fb5-459e-8fcc-c5c9c331914b"
#define CHARACTERISTIC_UUID "beb5483e-36e1-4688-b7f5-ea07361b26a8"

DHT dht(DHTPIN, DHTTYPE);

BLEServer* pServer = nullptr;
BLECharacteristic* pCharacteristic = nullptr;
bool deviceConnected = false;
bool oldDeviceConnected = false;

class MyServerCallbacks : public BLEServerCallbacks {
  void onConnect(BLEServer* pServer) override {
    deviceConnected = true;
    Serial.println("BLE: Aplikasi AvianCare disambungkan!");
  }

  void onDisconnect(BLEServer* pServer) override {
    deviceConnected = false;
    Serial.println("BLE: Aplikasi AvianCare diputuskan.");
  }
};

void setup() {
  Serial.begin(115200);
  delay(1500);
  Serial.println("=== Smart Poultry Farm (ESP32-H2): DHT22 + BLE ===");

  dht.begin();

  // Mulakan BLE dengan nama peranti AvianCare-Coop
  BLEDevice::init("AvianCare-Coop");
  pServer = BLEDevice::createServer();
  pServer->setCallbacks(new MyServerCallbacks());

  BLEService* pService = pServer->createService(SERVICE_UUID);
  pCharacteristic = pService->createCharacteristic(
    CHARACTERISTIC_UUID,
    BLECharacteristic::PROPERTY_READ |
    BLECharacteristic::PROPERTY_NOTIFY
  );
  pCharacteristic->addDescriptor(new BLE2902());

  pService->start();

  BLEAdvertising* pAdvertising = BLEDevice::getAdvertising();
  pAdvertising->addServiceUUID(SERVICE_UUID);
  pAdvertising->setScanResponse(true);
  BLEDevice::startAdvertising();

  Serial.println("BLE aktif! Menunggu sambungan daripada app AvianCare...");
}

void loop() {
  delay(2000); // Tunggu 2 saat antara bacaan

  float humidity = dht.readHumidity();
  float temperature = dht.readTemperature();

  if (isnan(humidity) || isnan(temperature)) {
    Serial.println("RALAT: Gagal membaca DHT22! Semak sambungan wayar di Pin 5, 3V3, dan G.");
    return;
  }

  Serial.print("Suhu: ");
  Serial.print(temperature);
  Serial.print(" °C  |  Kelembapan: ");
  Serial.print(humidity);
  Serial.println(" %");

  if (temperature >= 32.0) {
    Serial.println("⚠️ AMARAN HABA: Suhu reban melebihi 32°C! Kipas penyejuk dihidupkan.");
  }

  // Hantar data JSON padat melalui BLE jika disambungkan (<= 20 bytes)
  if (deviceConnected) {
    char payload[32];
    snprintf(payload, sizeof(payload), "{\"t\":%.1f,\"h\":%.1f}", temperature, humidity);
    pCharacteristic->setValue(payload);
    pCharacteristic->notify();
    Serial.print("BLE dihantar: ");
    Serial.println(payload);
  }

  // Mulakan semula advertising jika sambungan terputus
  if (!deviceConnected && oldDeviceConnected) {
    delay(500);
    pServer->startAdvertising();
    Serial.println("BLE: Memulakan semula advertising...");
    oldDeviceConnected = deviceConnected;
  }
  if (deviceConnected && !oldDeviceConnected) {
    oldDeviceConnected = deviceConnected;
  }
}
