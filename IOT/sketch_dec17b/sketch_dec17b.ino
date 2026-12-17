#include <DHT.h>

// Definisi Pin (sesuai wiring ESP32-S3)
#define SOIL_PIN 1      // Analog output Soil Moisture Sensor
#define DHT_PIN 4       // Data pin DHT22
#define DHT_TYPE DHT22

#define TRIG_PIN 5      // Trig pin HC-SR04
#define ECHO_PIN 18     // Echo pin HC-SR04

// Nilai kalibrasi Soil Moisture (ESP32-S3 ADC 12-bit: 0 - 4095)
// Sesuaikan setelah tes sensor di udara kering & di dalam air
const int DRY_VALUE = 2709; 
const int WET_VALUE = 1500; 

DHT dht(DHT_PIN, DHT_TYPE);

void setup() {
  Serial.begin(115200);
  delay(1000);

  // Inisialisasi sensor DHT22
  dht.begin();

  // Inisialisasi pin HC-SR04
  pinMode(TRIG_PIN, OUTPUT);
  pinMode(ECHO_PIN, INPUT);

  // Resolusi ADC ESP32-S3 (0 - 4095)
  analogReadResolution(12);

  Serial.println("ESP32-S3 Sensor Simulation Ready!");
  Serial.println("----------------------------------");
}

float readDistanceCM() {
  // Kirim pulsa trigger 10 microseconds
  digitalWrite(TRIG_PIN, LOW);
  delayMicroseconds(2);
  digitalWrite(TRIG_PIN, HIGH);
  delayMicroseconds(10);
  digitalWrite(TRIG_PIN, LOW);

  // Baca durasi echo dengan timeout 30ms (~5 meter max)
  long duration = pulseIn(ECHO_PIN, HIGH, 30000);
  if (duration == 0) {
    return -1.0; // Tidak ada objek / timeout
  }

  // Konversi waktu ke jarak (cm)
  return (duration * 0.0343) / 2.0;
}

void loop() {
  // 1. Baca Soil Moisture Sensor
  int soilRaw = analogRead(SOIL_PIN);
  int soilPercent = map(soilRaw, DRY_VALUE, WET_VALUE, 0, 100);
  soilPercent = constrain(soilPercent, 0, 100);

  // 2. Baca DHT22
  float humidity = dht.readHumidity();
  float temperature = dht.readTemperature(); // Celsius

  // 3. Baca HC-SR04
  float distance = readDistanceCM();

  // Tampilkan hasil ke Serial Monitor
  Serial.print("Soil Raw: ");
  Serial.print(soilRaw);
  Serial.print(" (");
  Serial.print(soilPercent);
  Serial.print("%) | ");

  if (isnan(humidity) || isnan(temperature)) {
    Serial.print("DHT22: Error membaca! | ");
  } else {
    Serial.print("Suhu: ");
    Serial.print(temperature, 1);
    Serial.print(" C | Lembap: ");
    Serial.print(humidity, 1);
    Serial.print(" % | ");
  }

  Serial.print("Jarak: ");
  if (distance < 0) {
    Serial.println("Out of range");
  } else {
    Serial.print(distance, 1);
    Serial.println(" cm");
  }

  // DHT22 butuh jeda minimal ~2 detik per pembacaan
  delay(2000);
}