# AvianCare

Aplikasi Flutter untuk memantau reban ayam telur pintar (ESP32E + Firebase + Gemini).

## Jalankan

Salin `dart_defines.example.json` kepada `dart_defines.json` dan isi nilai anda (fail ini tidak dimuat naik ke git).

```powershell
flutter run --dart-define-from-file=dart_defines.json
flutter test
flutter build apk --release --dart-define-from-file=dart_defines.json
```

App bermula dengan **data demo**. Tukar di *Profile > Data source > ESP32 (Firebase)*.

## Tetapan pilihan

| `--dart-define` | Kegunaan |
|---|---|
| `FIREBASE_WEB_API_KEY` | Guna Firebase Authentication (reset kata laluan melalui e-mel). Jika kosong, akaun disimpan pada peranti. |
| `FIREBASE_DB_URL` | URL Realtime Database lalai |
| `GEMINI_API_KEY` | Kunci AI lalai; boleh juga dimasukkan di *Profile* |

Kunci yang dibina ke dalam APK boleh diekstrak. Jangan kongsi APK yang mengandungi kunci Gemini.

## Struktur

| Folder | Isi |
|---|---|
| `lib/logic` | Had suhu, ammonia, makanan, air dan peraturan amaran |
| `lib/services` | Sumber data (simulator / Firebase), akaun, Gemini, tetapan |
| `lib/state` | Pengawal yang menyambungkan servis dengan skrin |
| `lib/screens`, `lib/widgets` | Antara muka |

## Kontrak dengan ESP32

App membaca `coops/coop1/current` setiap 3 saat, dalam format yang dihantar oleh
`esp32e_aviancare_firebase.ino`. Peranti dianggap *live* selagi `uptimeSec` berubah,
dan *offline* jika tidak berubah selama 20 saat. Had kipas dan pam dalam
`lib/logic/coop_rules.dart` mesti sama dengan firmware.

## Warna latar dan notifikasi

| Latar | Maksud | Contoh |
|---|---|---|
| Biasa | Normal | Semua bacaan selamat |
| Oren | Tindakan perlu diambil | Suhu melebihi 30°C, makanan atau air 25% ke bawah, ammonia 15 ppm ke atas, cucian perlu dibuat |
| Merah | Kritikal, bertindak segera | Suhu 33°C ke atas, makanan atau air 15% ke bawah, ammonia 25 ppm ke atas, ESP32 terputus |

Setiap masalah menghantar satu notifikasi apabila bermula dan sekali lagi jika menjadi
kritikal. Sambungan yang terputus hanya dimaklumkan selepas 5 minit. Hadnya berada dalam
`lib/logic/coop_rules.dart`.

Dengan ESP32 sebagai sumber data, `lib/services/background_monitor.dart` terus memantau
selepas app ditutup (Android sahaja) selagi pengguna log masuk dan notifikasi dihidupkan.

## Profil dalam Firebase (FR-11)

Apabila `FIREBASE_WEB_API_KEY` ditetapkan, profil disimpan di `users/<id pengguna>/profile`
dalam Realtime Database dan dibaca semula semasa log masuk. Tanpa internet, perubahan
disimpan pada telefon dan dihantar kemudian. Tanpa kunci itu, profil kekal pada telefon.

Tambah bahagian ini di dalam `"rules"` sedia ada supaya setiap pengguna hanya boleh
mencapai profil sendiri. Peraturan awam di peringkat atas (`".read": true`) akan
membatalkan perlindungan ini.

```json
"users": {
  "$uid": {
    ".read": "auth != null && auth.uid === $uid",
    ".write": "auth != null && auth.uid === $uid"
  }
}
```
