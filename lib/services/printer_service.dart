import 'dart:io';

import 'package:multicast_dns/multicast_dns.dart';

import '../models/app_settings.dart';
import '../models/printer_device.dart';
import 'ipp_client.dart';

class PrinterService {
  PrinterService(this._ipp);

  final IppClient _ipp;

  Future<List<PrinterDevice>> discover({Duration timeout = const Duration(seconds: 5)}) async {
    final client = MDnsClient();
    final found = <String, PrinterDevice>{};
    try {
      await client.start();
      await for (final ptr in client.lookup<PtrResourceRecord>(
        ResourceRecordQuery.serverPointer('_ipp._tcp.local'),
        timeout: timeout,
      )) {
        String? rp;
        String? model;
        await for (final txt in client.lookup<TxtResourceRecord>(
          ResourceRecordQuery.text(ptr.domainName),
          timeout: const Duration(milliseconds: 900),
        )) {
          final fields = txt.text.split(RegExp(r'[\x00\n]'));
          for (final field in fields) {
            if (field.startsWith('rp=')) rp = field.substring(3);
            if (field.startsWith('ty=')) model = field.substring(3);
          }
        }

        await for (final srv in client.lookup<SrvResourceRecord>(
          ResourceRecordQuery.service(ptr.domainName),
          timeout: const Duration(milliseconds: 1200),
        )) {
          final target = srv.target.endsWith('.')
              ? srv.target.substring(0, srv.target.length - 1)
              : srv.target;
          String host = target;
          await for (final ip in client.lookup<IPAddressResourceRecord>(
            ResourceRecordQuery.addressIPv4(srv.target),
            timeout: const Duration(milliseconds: 1200),
          )) {
            host = ip.address.address;
            break;
          }

          final path = '/${(rp == null || rp!.isEmpty) ? 'ipp/print' : rp!.replaceFirst(RegExp(r'^/+'), '')}';
          final displayName = _friendlyName(ptr.domainName, model);
          final device = PrinterDevice(
            name: displayName,
            host: host,
            port: srv.port,
            path: path,
            model: model,
          );
          found['$host:${srv.port}$path'] = device;
        }
      }
    } finally {
      client.stop();
    }
    return found.values.toList(growable: false);
  }

  Future<IppPrinterInfo> test(AppSettings settings) {
    _ensureConfigured(settings);
    return _ipp.getPrinterAttributes(
      host: settings.printerHost,
      port: settings.printerPort,
      path: settings.printerPath,
    );
  }

  Future<void> printFile(File jpeg, AppSettings settings) async {
    _ensureConfigured(settings);
    final info = await test(settings);
    if (info.formats.isNotEmpty && !info.formats.any((f) => f.toLowerCase() == 'image/jpeg')) {
      throw StateError(
        'Printer IPP tidak mengiklankan dukungan image/jpeg. Format yang tersedia: ${info.formats.join(', ')}',
      );
    }
    final media = _pick4x6Media(info.media);
    final mediaType = _pickPhotoMediaType(info.mediaTypes);
    await _ipp.printJpeg(
      host: settings.printerHost,
      port: settings.printerPort,
      path: settings.printerPath,
      jpeg: jpeg,
      jobName: 'Galerima ${DateTime.now().toIso8601String()}',
      mediaKeyword: media,
      mediaType: mediaType,
      requestColor: info.colorModes.map((e) => e.toLowerCase()).contains('color'),
      requestHighQuality: info.qualities.contains('5'),
    );
  }

  String? _pick4x6Media(List<String> values) {
    if (values.isEmpty) return null;
    const preferred = <String>[
      'na_index-4x6_4x6in',
      'om_100x150mm_100x150mm',
      'oe_photo-l_3.5x5in',
    ];
    for (final key in preferred) {
      if (values.contains(key)) return key;
    }
    for (final value in values) {
      final lower = value.toLowerCase();
      if (lower.contains('4x6') || lower.contains('100x150')) return value;
    }
    return null;
  }

  String? _pickPhotoMediaType(List<String> values) {
    if (values.isEmpty) return null;
    const preferred = <String>[
      'photographic-glossy',
      'photo-glossy',
      'stationery-coated',
    ];
    for (final key in preferred) {
      if (values.contains(key)) return key;
    }
    for (final value in values) {
      final lower = value.toLowerCase();
      if (lower.contains('photo') || lower.contains('gloss')) return value;
    }
    return null;
  }

  void _ensureConfigured(AppSettings settings) {
    if (settings.printerHost.trim().isEmpty) {
      throw StateError('Printer belum dipilih. Buka Settings dan pilih Epson L8050.');
    }
  }

  String _friendlyName(String serviceName, String? model) {
    if (model != null && model.trim().isNotEmpty) return model.trim();
    final first = serviceName.split('._ipp._tcp').first;
    return first.replaceAll(r'\\032', ' ').replaceAll('\\032', ' ');
  }
}
