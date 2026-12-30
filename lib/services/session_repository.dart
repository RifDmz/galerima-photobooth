import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:path_provider/path_provider.dart';

import '../models/session_record.dart';

class SessionRepository {
  Future<Directory> _root() async {
    final base = await getApplicationDocumentsDirectory();
    final root = Directory('${base.path}/photobooth_sessions');
    if (!await root.exists()) {
      await root.create(recursive: true);
    }
    return root;
  }

  Future<SessionRecord> createSession() async {
    final now = DateTime.now();
    final random = Random.secure().nextInt(0xFFFFFF).toRadixString(16).padLeft(6, '0');
    final id = '${_stamp(now)}_$random'.toUpperCase();
    final root = await _root();
    final directory = Directory('${root.path}/$id');
    await directory.create(recursive: true);

    final record = SessionRecord(
      id: id,
      directory: directory.path,
      startedAt: now,
    );
    await saveMetadata(record);
    return record;
  }

  String acceptedPhotoPath(SessionRecord record, int oneBasedIndex) {
    return '${record.directory}/${oneBasedIndex.toString().padLeft(2, '0')}.jpg';
  }

  String finalPhotoPath(SessionRecord record) => '${record.directory}/final.jpg';

  Future<void> saveMetadata(SessionRecord record) async {
    final file = File('${record.directory}/metadata.json');
    await file.writeAsString(
      const JsonEncoder.withIndent('  ').convert(record.toJson()),
      flush: true,
    );
  }

  Future<List<SessionRecord>> pendingUploads() async {
    final root = await _root();
    final records = <SessionRecord>[];
    await for (final entity in root.list()) {
      if (entity is! Directory) continue;
      final metadata = File('${entity.path}/metadata.json');
      if (!await metadata.exists()) continue;
      try {
        final json = jsonDecode(await metadata.readAsString()) as Map<String, dynamic>;
        final record = SessionRecord.fromJson(json);
        if (record.completedAt != null && record.uploadStatus != 'uploaded') {
          final finalFile = File(finalPhotoPath(record));
          if (await finalFile.exists()) records.add(record);
        }
      } catch (_) {
        // Corrupt metadata must not stop other queued sessions.
      }
    }
    records.sort((a, b) => a.startedAt.compareTo(b.startedAt));
    return records;
  }

  String _stamp(DateTime dt) =>
      '${dt.year}${_two(dt.month)}${_two(dt.day)}_${_two(dt.hour)}${_two(dt.minute)}${_two(dt.second)}';

  String _two(int value) => value.toString().padLeft(2, '0');
}
