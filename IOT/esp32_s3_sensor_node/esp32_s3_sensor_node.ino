/*
 * TrashCycleControl - Firmware ESP32-S3 IoT Node
 * Telemetry Sensor Node for Low-Smoke Incinerator, Smart Composter, and Plastic Pyrolysis
 *
 * Hardware Pin Mapping for ESP32-S3:
 * - Capacitive Soil Moisture v1.2 : GPIO 1 (ADC 12-bit)
 * - DHT22 (Temperature & Humidity): GPIO 4
 * - HC-SR04 Ultrasonic Sensor    : Trig -> GPIO 5, Echo -> GPIO 18 (5V Power, Common Ground)
 *
 * Data Transmission:
 * - WiFi + HTTPClient (HTTP POST JSON) every 5 seconds to Laravel Backend REST API.
 */

#include <WiFi.h>
#include <HTTPClient.h>
#include <ArduinoJson.h>
#include <DHT.h>

// ============================================================================
// 1. KONFIGURASI NETWORK & SERVER (SESUAIKAN IP LAPTOP/SERVER LOKAL)
// ============================================================================
const char* ssid = "pisang rebus";             // SSID WiFi Lokal
const char* password = "crkcrkce";     // Password WiFi Lokal
const char* serverUrl = "http://10.158.202.8:8000/api/sensor-data"; // Endpoint API Laravel Backend

// ID Perangkat Daur Ulang (1: Incinerator, 2: Smart Composter, 3: Pirolisis Plastik)
const int DEVICE_ID = 2;

// Interval pengiriman data (milidetik)
const unsigned long SEND_INTERVAL_MS = 5000;

// ============================================================================
// 2. PIN MAPPING & KONSTANTA SENSOR ESP32-S3
// ============================================================================
// A. Soil Moisture Sensor v1.2 (Capacitive)
#define SOIL_MOISTURE_PIN 1   // GPIO 1 (ADC1_CH0 pada ESP32-S3)
const int DRY_VALUE = 2800;   // Nilai ADC saat tanah/kompos KERING
const int WET_VALUE = 1500;   // Nilai ADC saat tanah/kompos BASAH

// B. DHT22 Temperature & Humidity Sensor
#define DHTPIN 4              // GPIO 4
#define DHTTYPE DHT22
DHT dht(DHTPIN, DHTTYPE);

// C. HC-SR04 Ultrasonic Distance Sensor
#define TRIG_PIN 5            // GPIO 5
#define ECHO_PIN 18           // GPIO 18

// Variabel Global Timer
unsigned long lastSendTime = 0;

// ============================================================================
// 3. FUNGSI READ SENSOR
// ============================================================================

// Membaca kelembapan tanah/kompos dalam persen (0 - 100%)
float readSoilMoisture() {
  int rawAdc = analogRead(SOIL_MOISTURE_PIN);
  rawAdc = constrain(rawAdc, WET_VALUE, DRY_VALUE);
  float percentage = map(rawAdc, DRY_VALUE, WET_VALUE, 0, 100);
  return percentage;
}

// Membaca jarak dari HC-SR04 dalam cm
float readUltrasonicDistance() {
  digitalWrite(TRIG_PIN, LOW);
  delayMicroseconds(2);
  digitalWrite(TRIG_PIN, HIGH);
  delayMicroseconds(10);
  digitalWrite(TRIG_PIN, LOW);

  long duration = pulseIn(ECHO_PIN, HIGH, 30000); // Timeout 30ms
  if (duration == 0) {
    return -1.0; // Fail-safe jika sensor terlepas
  }

  float distanceCm = (duration * 0.0343) / 2.0;
  return distanceCm;
}

// ============================================================================
// 4. INISIALISASI (SETUP)
// ============================================================================
void setup() {
  Serial.begin(115200);
  delay(1000);
  Serial.println("\n--- [INVENT] TrashCycleControl ESP32-S3 IoT Node Starting ---");

  // Inisialisasi Pin HC-SR04
  pinMode(TRIG_PIN, OUTPUT);
  pinMode(ECHO_PIN, INPUT);

  // Inisialisasi Sensor DHT22
  dht.begin();

  // Inisialisasi ADC ESP32-S3 (Resolution 12-bit: 0 - 4095)
  analogReadResolution(12);

  // Koneksi ke WiFi
  Serial.print("Menghubungkan ke WiFi: ");
  Serial.println(ssid);
  WiFi.begin(ssid, password);

  int attempts = 0;
  while (WiFi.status() != WL_CONNECTED && attempts < 20) {
    delay(500);
    Serial.print(".");
    attempts++;
  }

  if (WiFi.status() == WL_CONNECTED) {
    Serial.println("\n[WiFi] Terhubung!");
    Serial.print("[WiFi] IP Address ESP32-S3: ");
    Serial.println(WiFi.localIP());
  } else {
    Serial.println("\n[WiFi] Gagal terhubung. Mode Offline/Retry aktif.");
  }
}

// ============================================================================
// 5. LOOP UTAMA (PER 5 DETIK)
// ============================================================================
void loop() {
  // Pastikan WiFi tetap terhubung
  if (WiFi.status() != WL_CONNECTED) {
    Serial.println("[WiFi] Reconnecting...");
    WiFi.disconnect();
    WiFi.reconnect();
    delay(1000);
    return;
  }

  unsigned long currentMillis = millis();
  if (currentMillis - lastSendTime >= SEND_INTERVAL_MS) {
    lastSendTime = currentMillis;

    // A. Pembacaan Sensor Real-Time
    float temp = dht.readTemperature();
    float hum = dht.readHumidity();
    float soilMoisture = readSoilMoisture();
    float distance = readUltrasonicDistance();
    float pressure = 0.12; // Bar (Default pressure metric)

    // Handling Fail-safe jika DHT22 gagal dibaca
    if (isnan(temp) || isnan(hum)) {
      Serial.println("[Sensor Warning] Gagal membaca data dari DHT22!");
      temp = 28.5;
      hum = 60.0;
    }

    // Logging data sensor ke Serial Monitor
    Serial.println("\n================ Data Telemetry SCADA ================");
    Serial.printf("Device ID      : %d\n", DEVICE_ID);
    Serial.printf("Suhu (DHT22)   : %.2f °C\n", temp);
    Serial.printf("Kelembapan Air : %.2f %%\n", hum);
    Serial.printf("Kelembapan Tanah: %.2f %%\n", soilMoisture);
    Serial.printf("Jarak Ketinggian: %.2f cm\n", distance);
    Serial.printf("Tekanan Gas    : %.2f bar\n", pressure);
    Serial.println("======================================================");

    // B. Menyusun JSON Payload menggunakan ArduinoJson
    StaticJsonDocument<256> doc;
    doc["device_id"] = DEVICE_ID;
    doc["temperature"] = temp;
    doc["humidity"] = hum;
    doc["soil_moisture"] = soilMoisture;
    doc["distance"] = distance;
    doc["pressure"] = pressure;

    String jsonPayload;
    serializeJson(doc, jsonPayload);

    // C. Pengiriman Request HTTP POST ke Laravel Backend
    HTTPClient http;
    http.begin(serverUrl);
    http.addHeader("Content-Type", "application/json");

    Serial.print("[HTTP POST] Mengirim data ke: ");
    Serial.println(serverUrl);

    int httpResponseCode = http.POST(jsonPayload);

    if (httpResponseCode > 0) {
      String responseBody = http.getString();
      Serial.printf("[HTTP Success] Code: %d\n", httpResponseCode);
      Serial.print("[Server Response]: ");
      Serial.println(responseBody);
    } else {
      Serial.printf("[HTTP Error] Gagal mengirim POST, Error: %s\n", http.errorToString(httpResponseCode).c_str());
    }

    http.end();
  }
}
