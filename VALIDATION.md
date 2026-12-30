# Validation status

Yang sudah diverifikasi di workspace pembuatan:

- struktur source lengkap;
- manifest Android dan XML resources valid secara XML;
- filter USB Canon 1100D: VID 0x04A9 / PID 0x3217;
- template 1365×2048 RGBA dan enam window transparan tervalidasi;
- mapping 6 slot sesuai template Asep & Anggun;
- queue Google Drive hanya memproses session yang sudah lengkap dan memiliki `final.jpg`;
- retry Google Drive idempotent: folder sesi dipakai ulang dan nama file yang sudah ada tidak diunggah ulang;
- source bebas merge-conflict marker / placeholder TODO;
- helper Windows tersedia untuk bootstrap Gradle wrapper, `flutter pub get`, run, dan build APK.

Yang hanya bisa divalidasi pada hardware pemilik:

- handshake/live-view/shutter Canon EOS 1100D melalui USB host Xiaomi Pad 6;
- path/format IPP yang benar-benar diiklankan firmware Epson L8050 milik pengguna;
- hasil fisik 4R, feed, margin/borderless, dan profil kertas printer;
- OAuth Google Drive milik project Google Cloud pengguna.

Workspace pembuat tidak memiliki Flutter SDK atau hardware Canon/Epson/Xiaomi, sehingga `flutter analyze`, build APK, dan endurance test fisik tidak dapat dijalankan di sini. `RUN_ANDROID.bat` disediakan agar validasi build pertama dilakukan langsung pada environment Android/Flutter pengguna.
