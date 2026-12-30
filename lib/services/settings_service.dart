import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_settings.dart';

class SettingsService {
  static const _printerName = 'printer_name';
  static const _printerHost = 'printer_host';
  static const _printerPort = 'printer_port';
  static const _printerPath = 'printer_path';
  static const _driveFolderId = 'drive_folder_id';
  static const _driveFolderName = 'drive_folder_name';
  static const _countdownSeconds = 'countdown_seconds';

  Future<AppSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    return AppSettings(
      printerName: prefs.getString(_printerName) ?? '',
      printerHost: prefs.getString(_printerHost) ?? '',
      printerPort: prefs.getInt(_printerPort) ?? 631,
      printerPath: prefs.getString(_printerPath) ?? '/ipp/print',
      driveFolderId: prefs.getString(_driveFolderId) ?? 'root',
      driveFolderName:
          prefs.getString(_driveFolderName) ?? 'GALERIMA PHOTOBOOTH',
      countdownSeconds: prefs.getInt(_countdownSeconds) ?? 3,
    );
  }

  Future<void> save(AppSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await Future.wait(<Future<bool>>[
      prefs.setString(_printerName, settings.printerName),
      prefs.setString(_printerHost, settings.printerHost),
      prefs.setInt(_printerPort, settings.printerPort),
      prefs.setString(_printerPath, settings.printerPath),
      prefs.setString(_driveFolderId, settings.driveFolderId),
      prefs.setString(_driveFolderName, settings.driveFolderName),
      prefs.setInt(_countdownSeconds, settings.countdownSeconds),
    ]);
  }
}
