import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/app_settings.dart';
import '../models/hardware_device.dart';
import 'camera_service.dart';
import 'composer_service.dart';
import 'drive_service.dart';
import 'ipp_client.dart';
import 'printer_service.dart';
import 'session_repository.dart';
import 'settings_service.dart';
import 'upload_queue_service.dart';

class AppController extends ChangeNotifier {
  final settingsService = SettingsService();
  final camera = CameraService();
  final sessions = SessionRepository();
  late final ComposerService composer = ComposerService(sessions);
  late final PrinterService printer = PrinterService(IppClient());
  late final DriveService drive = DriveService(sessions);
  late final UploadQueueService uploads = UploadQueueService(drive, sessions);

  AppSettings settings = const AppSettings();
  bool cameraConnected = false;
  bool printerReachable = false;
  String? cameraName;
  String? printerStatusText;
  bool initialized = false;
  Timer? _uploadRetryTimer;

  Future<void> initialize() async {
    settings = await settingsService.load();
    await drive.restoreSession();
    await refreshHardwareStatus();
    initialized = true;
    notifyListeners();
    uploads.flush(settings);
    _uploadRetryTimer?.cancel();
    _uploadRetryTimer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => uploads.flush(settings),
    );
  }

  Future<void> refreshHardwareStatus() async {
    try {
      cameraConnected = await camera.isConnected();
      final cameras = await camera.listCameras();
      cameraName = cameras.isEmpty ? null : cameras.first.name;
    } catch (_) {
      cameraConnected = false;
      cameraName = null;
    }

    if (settings.printerHost.isNotEmpty) {
      try {
        final info = await printer.test(settings);
        printerReachable = true;
        printerStatusText = info.model;
      } catch (_) {
        printerReachable = false;
        printerStatusText = settings.printerName.isNotEmpty
            ? settings.printerName
            : settings.printerHost;
      }
    } else {
      printerReachable = false;
      printerStatusText = null;
    }
    notifyListeners();
  }

  Future<void> updateSettings(AppSettings value) async {
    settings = value;
    await settingsService.save(settings);
    notifyListeners();
  }

  Future<List<HardwareDevice>> usbDevices() => camera.listUsbDevices();
  @override
  void dispose() {
    _uploadRetryTimer?.cancel();
    camera.disconnect();
    super.dispose();
  }

}
