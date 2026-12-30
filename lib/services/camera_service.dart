import 'dart:typed_data';

import 'package:flutter/services.dart';

import '../models/hardware_device.dart';

class CameraService {
  static const MethodChannel _channel =
      MethodChannel('com.galerima.photobooth/hardware');

  Future<List<HardwareDevice>> listCameras() async {
    final raw = await _channel.invokeListMethod<dynamic>('listCameras') ??
        const <dynamic>[];
    return raw
        .whereType<Map<dynamic, dynamic>>()
        .map(HardwareDevice.fromMap)
        .toList(growable: false);
  }

  Future<List<HardwareDevice>> listUsbDevices() async {
    final raw = await _channel.invokeListMethod<dynamic>('listUsbDevices') ??
        const <dynamic>[];
    return raw
        .whereType<Map<dynamic, dynamic>>()
        .map(HardwareDevice.fromMap)
        .toList(growable: false);
  }

  Future<void> connect() async {
    await _channel.invokeMethod<void>('connectCamera');
  }

  Future<void> disconnect() async {
    await _channel.invokeMethod<void>('disconnectCamera');
  }

  Future<bool> isConnected() async {
    return await _channel.invokeMethod<bool>('cameraStatus') ?? false;
  }

  Future<void> startLiveView() async {
    await _channel.invokeMethod<void>('startLiveView');
  }

  Future<void> stopLiveView() async {
    await _channel.invokeMethod<void>('stopLiveView');
  }

  Future<Uint8List?> getLiveViewFrame() async {
    return _channel.invokeMethod<Uint8List>('getLiveViewFrame');
  }

  Future<String> capturePhoto(String destinationPath) async {
    final result = await _channel.invokeMethod<String>(
      'capturePhoto',
      <String, dynamic>{'destinationPath': destinationPath},
    );
    if (result == null || result.isEmpty) {
      throw StateError('Kamera tidak mengembalikan file hasil foto.');
    }
    return result;
  }
}
