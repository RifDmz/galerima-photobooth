@echo off
setlocal EnableExtensions
cd /d "%~dp0"

where flutter >nul 2>nul
if errorlevel 1 (
  echo [ERROR] Flutter tidak ditemukan di PATH.
  echo Install Flutter stable lalu buka terminal baru.
  exit /b 1
)

where adb >nul 2>nul
if errorlevel 1 (
  echo [WARN] adb tidak ada di PATH. Flutter masih bisa menemukan Android SDK jika sudah dikonfigurasi.
)

if not exist "android\gradle\wrapper\gradle-wrapper.jar" (
  echo [INFO] Menyiapkan official Gradle wrapper dari Flutter SDK...
  set "TMPSEED=%TEMP%\galerima_flutter_seed_%RANDOM%%RANDOM%"
  flutter create --platforms=android --org com.galerima --project-name galerima_wrapper_seed "%TMPSEED%"
  if errorlevel 1 exit /b 1
  copy /Y "%TMPSEED%\android\gradlew" "android\gradlew" >nul
  copy /Y "%TMPSEED%\android\gradlew.bat" "android\gradlew.bat" >nul
  copy /Y "%TMPSEED%\android\gradle\wrapper\gradle-wrapper.jar" "android\gradle\wrapper\gradle-wrapper.jar" >nul
  if not exist "android\local.properties" (
    copy /Y "%TMPSEED%\android\local.properties" "android\local.properties" >nul
  )
  rmdir /S /Q "%TMPSEED%"
)

echo [INFO] Flutter packages...
call flutter pub get
if errorlevel 1 exit /b 1

echo [OK] Bootstrap selesai.
exit /b 0
