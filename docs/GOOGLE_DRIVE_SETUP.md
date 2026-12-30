# Google Drive Setup

Integrasi Google Drive sudah ada di source code. Satu hal yang tidak bisa disertakan ke project orang lain adalah identitas OAuth milik akun Google pemilik aplikasi.

## 1. Google Cloud

1. Buka Google Cloud Console.
2. Buat/select project untuk Galerima Photobooth.
3. Enable **Google Drive API**.
4. Konfigurasi OAuth consent screen.
5. Saat aplikasi masih Testing, tambahkan akun Google yang dipakai booth sebagai **Test user**.
6. Buat OAuth Client ID tipe **Android**.

Gunakan:

```text
Package name: com.galerima.photobooth
```

Untuk mendapatkan SHA-1 debug di Windows:

```bat
keytool -list -v -alias androiddebugkey -keystore "%USERPROFILE%\.android\debug.keystore" -storepass android -keypass android
```

Daftarkan SHA-1 tersebut ke Android OAuth Client.

> Untuk APK production dengan keystore sendiri, daftarkan SHA-1 keystore production juga.

## 2. Di aplikasi

1. Buka Settings → Google Drive.
2. Default Parent Folder ID adalah `root`, sehingga session folder dibuat di My Drive root.
3. Jika ingin folder tertentu, buka folder tersebut di browser dan salin folder ID dari URL, lalu masukkan ke field `Parent Google Drive Folder ID`.
4. Tekan `LOGIN GOOGLE DRIVE`.
5. Izinkan akses Drive.

Setiap session membuat folder sendiri:

```text
<SESSION_ID>/
├── 01.jpg
├── 02.jpg
├── 03.jpg
├── 04.jpg
├── 05.jpg
├── 06.jpg
└── final.jpg
```

## 3. Offline behavior

Print tidak menunggu upload. Jika internet mati:

```text
uploadStatus = pending
```

Foto tetap aman di local app storage. Saat app dibuka kembali / koneksi tersedia, queue dicoba lagi.

## Catatan scope

Aplikasi menggunakan scope Google Drive karena user boleh menentukan existing folder ID. Jika project nantinya dipublikasikan secara umum, evaluasi ulang scope dan proses verifikasi Google OAuth sesuai kebutuhan distribusi.
