@echo off
setlocal
cd /d "%~dp0"
call BOOTSTRAP.bat
if errorlevel 1 exit /b 1

echo.
echo [INFO] Device yang terdeteksi:
flutter devices

echo.
if "%~1"=="" (
  flutter run
) else (
  flutter run -d "%~1"
)
