import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;

import '../models/session_record.dart';
import 'session_repository.dart';

class ComposerService {
  ComposerService(this._sessions);

  final SessionRepository _sessions;

  static const List<_Slot> _slots = <_Slot>[
    _Slot(76, 460, 532, 364),
    _Slot(99, 887, 523, 358),
    _Slot(67, 1321, 542, 354),
    _Slot(777, 487, 515, 344),
    _Slot(784, 916, 527, 342),
    _Slot(752, 1326, 544, 352),
  ];

  Future<File> compose(SessionRecord record) async {
    final overlayData = await rootBundle.load('assets/images/template_overlay.png');
    final overlay = img.decodePng(overlayData.buffer.asUint8List());
    if (overlay == null) {
      throw StateError('Template overlay gagal dibaca.');
    }

    final canvas = img.Image(
      width: overlay.width,
      height: overlay.height,
      numChannels: 4,
    )..clear(img.ColorRgba8(255, 255, 255, 255));

    for (var i = 0; i < _slots.length; i++) {
      final sourceFile = File(_sessions.acceptedPhotoPath(record, i + 1));
      if (!await sourceFile.exists()) {
        throw StateError('Foto ${i + 1} tidak ditemukan.');
      }
      final decoded = img.decodeImage(await sourceFile.readAsBytes());
      if (decoded == null) {
        throw StateError('Foto ${i + 1} rusak atau format tidak didukung.');
      }
      final slot = _slots[i];
      final fitted = _cover(decoded, slot.width, slot.height);
      img.compositeImage(
        canvas,
        fitted,
        dstX: slot.x,
        dstY: slot.y,
      );
    }

    img.compositeImage(canvas, overlay);
    final output = File(_sessions.finalPhotoPath(record));
    final Uint8List bytes = Uint8List.fromList(img.encodeJpg(canvas, quality: 96));
    await output.writeAsBytes(bytes, flush: true);
    return output;
  }

  img.Image _cover(img.Image source, int targetWidth, int targetHeight) {
    source = img.bakeOrientation(source);
    final sourceRatio = source.width / source.height;
    final targetRatio = targetWidth / targetHeight;

    late img.Image cropped;
    if (sourceRatio > targetRatio) {
      final cropWidth = (source.height * targetRatio).round();
      final x = ((source.width - cropWidth) / 2).round();
      cropped = img.copyCrop(
        source,
        x: x,
        y: 0,
        width: cropWidth,
        height: source.height,
      );
    } else {
      final cropHeight = (source.width / targetRatio).round();
      final y = ((source.height - cropHeight) / 2).round();
      cropped = img.copyCrop(
        source,
        x: 0,
        y: y,
        width: source.width,
        height: cropHeight,
      );
    }

    return img.copyResize(
      cropped,
      width: targetWidth,
      height: targetHeight,
      interpolation: img.Interpolation.cubic,
    );
  }
}

class _Slot {
  const _Slot(this.x, this.y, this.width, this.height);

  final int x;
  final int y;
  final int width;
  final int height;
}
