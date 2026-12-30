import 'dart:io';

import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:http/http.dart' as http;

import '../models/session_record.dart';
import 'session_repository.dart';

class DriveService {
  DriveService(this._sessions);

  static const _scope = 'https://www.googleapis.com/auth/drive';
  final SessionRepository _sessions;
  final GoogleSignIn _signIn = GoogleSignIn(scopes: const <String>[_scope]);

  GoogleSignInAccount? get currentUser => _signIn.currentUser;

  Future<GoogleSignInAccount?> restoreSession() => _signIn.signInSilently();
  Future<GoogleSignInAccount?> signIn() => _signIn.signIn();
  Future<void> signOut() => _signIn.signOut();

  Future<String> uploadSession(
    SessionRecord record, {
    required String parentFolderId,
  }) async {
    if (parentFolderId.trim().isEmpty) {
      throw StateError('Google Drive Folder ID belum diisi.');
    }
    final account = _signIn.currentUser ?? await _signIn.signInSilently();
    if (account == null) {
      throw StateError('Google Drive belum login.');
    }
    final auth = await account.authentication;
    final accessToken = auth.accessToken;
    if (accessToken == null || accessToken.isEmpty) {
      throw StateError('Google Sign-In tidak memberikan access token.');
    }

    final client = _BearerClient(accessToken);
    final api = drive.DriveApi(client);
    try {
      var folderId = record.driveFolderId;
      if (folderId == null || folderId.isEmpty) {
        final folderMeta = drive.File()
          ..name = record.id
          ..mimeType = 'application/vnd.google-apps.folder'
          ..parents = <String>[parentFolderId];
        final created = await api.files.create(folderMeta, $fields: 'id,name');
        folderId = created.id;
        if (folderId == null || folderId.isEmpty) {
          throw StateError('Gagal membuat folder sesi di Google Drive.');
        }
        record.driveFolderId = folderId;
        await _sessions.saveMetadata(record);
      }

      final activeFolderId = folderId;
      if (activeFolderId == null || activeFolderId.isEmpty) {
        throw StateError('Folder Google Drive sesi tidak tersedia.');
      }

      for (var i = 1; i <= 6; i++) {
        final file = File(_sessions.acceptedPhotoPath(record, i));
        await _uploadFile(
          api,
          file,
          '${i.toString().padLeft(2, '0')}.jpg',
          activeFolderId,
        );
      }
      await _uploadFile(
        api,
        File(_sessions.finalPhotoPath(record)),
        'final.jpg',
        activeFolderId,
      );
      return activeFolderId;
    } finally {
      client.close();
    }
  }

  Future<void> _uploadFile(
    drive.DriveApi api,
    File file,
    String name,
    String folderId,
  ) async {
    if (!await file.exists()) {
      throw StateError('File upload tidak ditemukan: ${file.path}');
    }
    if (await _remoteFileExists(api, name, folderId)) return;
    final length = await file.length();
    final metadata = drive.File()
      ..name = name
      ..parents = <String>[folderId];
    await api.files.create(
      metadata,
      uploadMedia: drive.Media(file.openRead(), length, contentType: 'image/jpeg'),
      $fields: 'id,name',
    );
  }

  Future<bool> _remoteFileExists(
    drive.DriveApi api,
    String name,
    String folderId,
  ) async {
    final escapedName = name.replaceAll("'", "\\'");
    final escapedFolder = folderId.replaceAll("'", "\\'");
    final result = await api.files.list(
      q: "'$escapedFolder' in parents and name = '$escapedName' and trashed = false",
      spaces: 'drive',
      $fields: 'files(id,name)',
      pageSize: 1,
    );
    return result.files?.isNotEmpty == true;
  }
}

class _BearerClient extends http.BaseClient {
  _BearerClient(this.token);

  final String token;
  final http.Client _inner = http.Client();

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers['Authorization'] = 'Bearer $token';
    return _inner.send(request);
  }

  @override
  void close() => _inner.close();
}
