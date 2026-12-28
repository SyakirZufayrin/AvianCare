# AvianCare

Sistem reban ayam telur pintar (projek tahun akhir): ESP32E membaca sensor dan mengawal
kipas serta pam, menghantar data ke Firebase, dan aplikasi Flutter memaparkannya bersama
amaran dan penasihat AI.

| Folder | Isi |
|---|---|
| [`aviancare_app`](aviancare_app) | Aplikasi Flutter terkini |
| [`esp32e_aviancare_firebase`](esp32e_aviancare_firebase) | Firmware ESP32E (Wi-Fi + Firebase) |
| [`aviancare`](aviancare) | Aplikasi versi pertama |
| [`esp32_h2_aviancare`](esp32_h2_aviancare) | Firmware percubaan ESP32-H2 (Bluetooth) |

## Persediaan

Rahsia tidak disimpan dalam repo. Salin fail contoh dan isi nilai anda:

- `esp32e_aviancare_firebase/secrets.example.h` → `secrets.h`
- `aviancare_app/dart_defines.example.json` → `dart_defines.json`
