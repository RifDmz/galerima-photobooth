# QUICK START — Galerima Photobooth

## Hardware

- Xiaomi Pad 6: Android kiosk.
- Canon EOS 1100D: USB ke tablet melalui USB-C OTG / powered hub.
- Epson L8050: Wi-Fi/router yang sama dengan tablet (IPP silent print).
- Printer tetap boleh disambungkan USB ke perangkat lain, tetapi aplikasi Android ini mengirim job melalui jaringan agar tidak membuka dialog print Android.

## Jalankan

1. Install Flutter stable terbaru dan Android SDK di Windows.
2. Aktifkan Developer options + USB debugging Xiaomi Pad 6.
3. Ekstrak folder project tanpa mengubah struktur.
4. Double-click `RUN_ANDROID.bat`.
5. Setelah aplikasi terbuka, masuk Settings.

## Test Canon

1. Masukkan SD card Canon.
2. Auto power off = Disable.
3. Mode P/Av/Tv/M.
4. Hubungkan Canon ke OTG/powered hub, lalu nyalakan kamera.
5. Settings → SCAN USB → TEST CAMERA → izinkan akses USB Android.

## Test Epson

1. Hubungkan Epson L8050 dan Xiaomi Pad 6 ke router Wi-Fi yang sama.
2. Settings → CARI PRINTER.
3. Pilih L8050 → TEST KONEKSI → TEST PRINT.
4. Kalau discovery gagal, isi IP L8050 manual, port 631, dan path IPP hasil Web Config/discovery. Fallback `/ipp/print`.

## Google Drive

Foto/print dapat dites tanpa Drive. Untuk upload otomatis, ikuti `docs/GOOGLE_DRIVE_SETUP.md` sekali saja lalu login dari Settings.

## Flow customer

Home → Start → countdown → Foto 1 → Preview Retake/Next → ... → Foto 6 → Final template → Print → upload queue → Success → Home.
