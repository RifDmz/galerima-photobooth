import '../models/app_settings.dart';
import '../models/session_record.dart';
import 'drive_service.dart';
import 'session_repository.dart';

class UploadQueueService {
  UploadQueueService(this._drive, this._sessions);

  final DriveService _drive;
  final SessionRepository _sessions;
  bool _running = false;

  Future<void> enqueueAndTry(SessionRecord record, AppSettings settings) async {
    record.uploadStatus = 'pending';
    await _sessions.saveMetadata(record);
    await flush(settings);
  }

  Future<void> flush(AppSettings settings) async {
    if (_running || settings.driveFolderId.trim().isEmpty) return;
    _running = true;
    try {
      final pending = await _sessions.pendingUploads();
      for (final record in pending) {
        try {
          record.uploadStatus = 'uploading';
          await _sessions.saveMetadata(record);
          await _drive.uploadSession(record, parentFolderId: settings.driveFolderId);
          record.uploadStatus = 'uploaded';
          await _sessions.saveMetadata(record);
        } catch (_) {
          record.uploadStatus = 'pending';
          await _sessions.saveMetadata(record);
          break;
        }
      }
    } finally {
      _running = false;
    }
  }
}
