# Galerima Photobooth — Android / Flutter

Aplikasi photobooth full Android untuk event **Asep & Anggun — 27 September 2026**.
Target perangkat:

- Xiaomi Pad 6 sebagai layar kiosk.
- Canon EOS 1100D melalui USB OTG/PTP.
- Epson L8050 melalui Wi-Fi lokal / IPP untuk silent print tanpa dialog Android.
- Google Drive untuk backup 6 foto mentah yang disetujui + 1 hasil template per sesi.

## Flow aplikasi

1. Home screen → `MULAI FOTO`.
2. Canon live view tampil di tablet.
3. Countdown otomatis → foto 1.
4. Preview → `AMBIL ULANG` atau `LANJUT`.
5. Diulang sampai 6 foto diterima.
6. Enam foto otomatis ditempatkan ke template `Asep & Anggun`.
7. File final dikirim langsung ke Epson L8050.
8. Upload Google Drive berjalan di background dan tidak menahan proses print.
9. Selesai → otomatis kembali ke Home.

Hanya foto yang diterima user yang dipertahankan. Retake menimpa foto pada nomor sesi yang sama.

## Menjalankan pertama kali di Windows

### 1. Prasyarat

Pasang:

- Flutter stable + Android SDK.
- Android Studio atau Android command-line tools.
- USB debugging pada Xiaomi Pad 6.

Pastikan:

```bat
flutter doctor
flutter devices
```

Xiaomi Pad 6 muncul sebagai Android device.

### 2. Jalankan helper

Double-click:

```text
RUN_ANDROID.bat
```

atau dari terminal:

```bat
RUN_ANDROID.bat
```

Script akan:

- mengecek Flutter;
- membuat Gradle wrapper resmi jika belum ada;
- menjalankan `flutter pub get`;
- menjalankan aplikasi ke device Android.

Jika ada beberapa Android device:

```bat
RUN_ANDROID.bat <device-id>
```

## Setup Canon EOS 1100D

Sebelum event:

1. Pasang SD card ke Canon.
2. Isi baterai penuh atau gunakan dummy battery/AC coupler untuk pemakaian panjang.
3. Set **Auto power off = Disable**.
4. Gunakan mode foto (`P`, `Av`, `Tv`, atau `M`), bukan playback.
5. Sambungkan Canon ke Xiaomi Pad 6 melalui kabel USB + USB-C OTG/powered hub yang stabil.
6. Nyalakan kamera.
7. Buka aplikasi → Settings → `SCAN USB` → `TEST CAMERA`.
8. Pada koneksi pertama Android akan meminta izin akses USB. Izinkan.

Target USB Canon 1100D yang dipakai aplikasi: VID `0x04A9`, PID `0x3217`.

## Setup Epson L8050

Mode full Android ini sengaja menggunakan **Wi-Fi/IPP**, bukan kabel USB printer. Alasannya: Android tidak menyediakan driver ESC/P-R L8050 generik untuk silent USB printing. Jalur Wi-Fi IPP memungkinkan aplikasi mengirim print job tanpa membuka dialog Print Android.

1. Hubungkan Epson L8050 ke Wi-Fi/router yang sama dengan Xiaomi Pad 6.
2. Buka Settings → Epson L8050 → `CARI PRINTER`.
3. Pilih printer hasil discovery.
4. Tekan `TEST KONEKSI`.
5. Tekan `TEST PRINT`.
6. Jika mDNS tidak menemukan printer, masukkan IP printer secara manual. Default port IPP adalah `631`. Path sebaiknya mengikuti hasil discovery printer; fallback aplikasi adalah `/ipp/print`.

Aplikasi membaca `document-format-supported` dan `media-supported`. Jika firmware printer tidak menerima JPEG langsung melalui IPP, aplikasi akan menampilkan error yang eksplisit, bukan diam-diam membuka dialog sistem.

## Setup Google Drive

Lihat `docs/GOOGLE_DRIVE_SETUP.md`.

Tanpa Google Drive pun proses foto dan print tetap berjalan. Session akan tetap tersimpan lokal dengan status upload pending.

## File sesi lokal

Di private application storage Android:

```text
photobooth_sessions/
└── 20260927_142304_A8F3C1/
    ├── 01.jpg
    ├── 02.jpg
    ├── 03.jpg
    ├── 04.jpg
    ├── 05.jpg
    ├── 06.jpg
    ├── final.jpg
    └── metadata.json
```

`final.jpg` berukuran `1365 × 2048 px`, mengikuti template yang diberikan.

## Build APK

```bat
BUILD_APK.bat
```

Output Flutter standar:

```text
build\app\outputs\flutter-apk\app-release.apk
```

Untuk distribusi production, ganti debug signing config dengan production keystore milik sendiri.

## Struktur kode penting

```text
lib/
├── screens/
│   ├── home_screen.dart
│   ├── capture_screen.dart
│   ├── processing_screen.dart
│   ├── success_screen.dart
│   └── settings_screen.dart
├── services/
│   ├── camera_service.dart
│   ├── composer_service.dart
│   ├── printer_service.dart
│   ├── ipp_client.dart
│   ├── drive_service.dart
│   └── upload_queue_service.dart
└── ...

android/app/src/main/kotlin/com/galerima/photobooth/
├── MainActivity.kt
└── CanonPtpCamera.kt
```

`CanonPtpCamera.kt` adalah native Android layer untuk USB/PTP Canon. Flutter berkomunikasi dengannya melalui `MethodChannel`.

## Checklist sebelum dipakai di acara

Mulai dari `QUICK_START.md`, lalu jalankan `scripts\PRE_EVENT_CHECKLIST.md` dan lakukan minimal 20–30 sesi test berturut-turut menggunakan hardware sebenarnya. Status verifikasi build/hardware dijelaskan transparan di `VALIDATION.md`.
