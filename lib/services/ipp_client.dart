import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

class IppPrinterInfo {
  const IppPrinterInfo({
    required this.name,
    required this.model,
    required this.formats,
    required this.media,
    required this.mediaTypes,
    required this.colorModes,
    required this.qualities,
  });

  final String name;
  final String model;
  final List<String> formats;
  final List<String> media;
  final List<String> mediaTypes;
  final List<String> colorModes;
  final List<String> qualities;
}

class IppClient {
  IppClient({http.Client? httpClient}) : _http = httpClient ?? http.Client();

  final http.Client _http;
  int _requestId = 1;

  Future<IppPrinterInfo> getPrinterAttributes({
    required String host,
    required int port,
    required String path,
  }) async {
    final uri = _httpUri(host, port, path);
    final printerUri = 'ipp://$host:$port${_normalizePath(path)}';
    final writer = _IppWriter(operation: 0x000B, requestId: _requestId++);
    writer.operationAttributes(printerUri);
    writer.keyword('requested-attributes', 'all');
    final response = await _post(uri, writer.finish());
    final parsed = _IppResponse.parse(response.bodyBytes);
    parsed.throwIfError();
    return IppPrinterInfo(
      name: parsed.first('printer-name') ?? host,
      model: parsed.first('printer-make-and-model') ?? 'IPP Printer',
      formats: parsed.values('document-format-supported'),
      media: parsed.values('media-supported'),
      mediaTypes: parsed.values('media-type-supported'),
      colorModes: parsed.values('print-color-mode-supported'),
      qualities: parsed.values('print-quality-supported'),
    );
  }

  Future<void> printJpeg({
    required String host,
    required int port,
    required String path,
    required File jpeg,
    String jobName = 'Galerima Photobooth',
    String? mediaKeyword,
    String? mediaType,
    bool requestColor = false,
    bool requestHighQuality = false,
  }) async {
    if (!await jpeg.exists()) {
      throw StateError('File cetak tidak ditemukan: ${jpeg.path}');
    }
    final uri = _httpUri(host, port, path);
    final printerUri = 'ipp://$host:$port${_normalizePath(path)}';
    final writer = _IppWriter(operation: 0x0002, requestId: _requestId++);
    writer.operationAttributes(printerUri);
    writer.nameWithoutLanguage('job-name', jobName);
    writer.mimeType('document-format', 'image/jpeg');
    writer.beginJobAttributes();
    if (requestColor) writer.keyword('print-color-mode', 'color');
    if (requestHighQuality) writer.enumValue('print-quality', 5);
    // Common PWG keyword for 4x6 inch. Epson may map this to 10x15 cm.
    if (mediaKeyword != null && mediaKeyword.isNotEmpty) {
      writer.keyword('media', mediaKeyword);
    }
    if (mediaType != null && mediaType.isNotEmpty) {
      writer.keyword('media-type', mediaType);
    }
    final ippHeader = writer.finish();
    final document = await jpeg.readAsBytes();
    final payload = Uint8List(ippHeader.length + document.length)
      ..setRange(0, ippHeader.length, ippHeader)
      ..setRange(ippHeader.length, ippHeader.length + document.length, document);

    final response = await _post(uri, payload, timeout: const Duration(seconds: 90));
    final parsed = _IppResponse.parse(response.bodyBytes);
    parsed.throwIfError();
  }

  Future<http.Response> _post(
    Uri uri,
    Uint8List body, {
    Duration timeout = const Duration(seconds: 12),
  }) async {
    final response = await _http
        .post(
          uri,
          headers: const <String, String>{
            'Content-Type': 'application/ipp',
            'Accept': 'application/ipp',
          },
          body: body,
        )
        .timeout(timeout);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw HttpException('Printer menjawab HTTP ${response.statusCode}.', uri: uri);
    }
    return response;
  }

  Uri _httpUri(String host, int port, String path) {
    return Uri(
      scheme: 'http',
      host: host,
      port: port,
      path: _normalizePath(path),
    );
  }

  String _normalizePath(String path) => path.startsWith('/') ? path : '/$path';
}

class _IppWriter {
  _IppWriter({required int operation, required int requestId}) {
    _u8(0x02); // IPP 2.0
    _u8(0x00);
    _u16(operation);
    _u32(requestId);
    _u8(0x01); // operation-attributes-tag
  }

  final BytesBuilder _bytes = BytesBuilder(copy: false);

  void operationAttributes(String printerUri) {
    charset('attributes-charset', 'utf-8');
    naturalLanguage('attributes-natural-language', 'en');
    uri('printer-uri', printerUri);
    nameWithoutLanguage('requesting-user-name', 'galerima');
  }

  void beginJobAttributes() => _u8(0x02);

  void charset(String name, String value) => _attribute(0x47, name, value);
  void naturalLanguage(String name, String value) => _attribute(0x48, name, value);
  void uri(String name, String value) => _attribute(0x45, name, value);
  void keyword(String name, String value) => _attribute(0x44, name, value);
  void mimeType(String name, String value) => _attribute(0x49, name, value);
  void nameWithoutLanguage(String name, String value) => _attribute(0x42, name, value);

  void integer(String name, int value) => _numericAttribute(0x21, name, value);
  void enumValue(String name, int value) => _numericAttribute(0x23, name, value);

  void _attribute(int tag, String name, String value) {
    final nameBytes = utf8.encode(name);
    final valueBytes = utf8.encode(value);
    _u8(tag);
    _u16(nameBytes.length);
    _bytes.add(nameBytes);
    _u16(valueBytes.length);
    _bytes.add(valueBytes);
  }

  void _numericAttribute(int tag, String name, int value) {
    final nameBytes = utf8.encode(name);
    _u8(tag);
    _u16(nameBytes.length);
    _bytes.add(nameBytes);
    _u16(4);
    _u32(value);
  }

  Uint8List finish() {
    _u8(0x03); // end-of-attributes-tag
    return _bytes.takeBytes();
  }

  void _u8(int value) => _bytes.addByte(value & 0xFF);
  void _u16(int value) => _bytes.add(<int>[(value >> 8) & 0xFF, value & 0xFF]);
  void _u32(int value) => _bytes.add(<int>[
        (value >> 24) & 0xFF,
        (value >> 16) & 0xFF,
        (value >> 8) & 0xFF,
        value & 0xFF,
      ]);
}

class _IppResponse {
  _IppResponse(this.statusCode, this.attributes);

  final int statusCode;
  final Map<String, List<String>> attributes;

  List<String> values(String key) => attributes[key] ?? const <String>[];
  String? first(String key) => values(key).isEmpty ? null : values(key).first;

  void throwIfError() {
    // 0x0000..0x00FF are successful; 0x0100.. informational/redirection.
    if (statusCode >= 0x0400) {
      throw StateError('IPP printer error 0x${statusCode.toRadixString(16).padLeft(4, '0')}.');
    }
  }

  static _IppResponse parse(Uint8List data) {
    if (data.length < 8) throw const FormatException('Respon IPP terlalu pendek.');
    final bd = ByteData.sublistView(data);
    final status = bd.getUint16(2, Endian.big);
    var offset = 8;
    String currentName = '';
    final attrs = <String, List<String>>{};

    while (offset < data.length) {
      final tag = data[offset++];
      if (tag == 0x03) break;
      if (tag <= 0x0F) {
        currentName = '';
        continue;
      }
      if (offset + 2 > data.length) break;
      final nameLength = (data[offset] << 8) | data[offset + 1];
      offset += 2;
      if (offset + nameLength > data.length) break;
      if (nameLength > 0) {
        currentName = utf8.decode(data.sublist(offset, offset + nameLength), allowMalformed: true);
      }
      offset += nameLength;
      if (offset + 2 > data.length) break;
      final valueLength = (data[offset] << 8) | data[offset + 1];
      offset += 2;
      if (offset + valueLength > data.length) break;
      final valueBytes = data.sublist(offset, offset + valueLength);
      offset += valueLength;
      if (currentName.isEmpty) continue;

      String value;
      if ((tag == 0x21 || tag == 0x23) && valueLength == 4) {
        final v = ByteData.sublistView(Uint8List.fromList(valueBytes)).getInt32(0, Endian.big);
        value = '$v';
      } else if (tag == 0x22 && valueLength == 1) {
        value = valueBytes.first == 0 ? 'false' : 'true';
      } else {
        value = utf8.decode(valueBytes, allowMalformed: true);
      }
      attrs.putIfAbsent(currentName, () => <String>[]).add(value);
    }
    return _IppResponse(status, attrs);
  }
}
