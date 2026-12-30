@echo off
setlocal
cd /d "%~dp0"
call BOOTSTRAP.bat
if errorlevel 1 exit /b 1

flutter build apk --release
if errorlevel 1 exit /b 1

echo.
echo APK: build\app\outputs\flutter-apk\app-release.apk
