import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:image/image.dart' as img;

import '../models/app_settings.dart';
import '../models/hardware_device.dart';
import '../models/printer_device.dart';
import '../services/app_controller.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _host;
  late final TextEditingController _port;
  late final TextEditingController _path;
  late final TextEditingController _driveFolder;
  late int _countdown;
  bool _cameraBusy = false;
  bool _printerBusy = false;
  bool _driveBusy = false;
  List<HardwareDevice> _cameras = const <HardwareDevice>[];
  List<HardwareDevice> _usb = const <HardwareDevice>[];
  List<PrinterDevice> _printers = const <PrinterDevice>[];
  String? _cameraResult;
  String? _printerResult;

  @override
  void initState() {
    super.initState();
    final s = widget.controller.settings;
    _host = TextEditingController(text: s.printerHost);
    _port = TextEditingController(text: '${s.printerPort}');
    _path = TextEditingController(text: s.printerPath);
    _driveFolder = TextEditingController(text: s.driveFolderId);
    _countdown = s.countdownSeconds;
    _scanUsb();
  }

  @override
  void dispose() {
    _host.dispose();
    _port.dispose();
    _path.dispose();
    _driveFolder.dispose();
    super.dispose();
  }

  Future<void> _scanUsb() async {
    setState(() => _cameraBusy = true);
    try {
      final cameras = await widget.controller.camera.listCameras();
      final usb = await widget.controller.usbDevices();
      if (!mounted) return;
      setState(() {
        _cameras = cameras;
        _usb = usb;
        _cameraResult = cameras.isEmpty
            ? 'Canon belum terdeteksi. Cek kabel OTG/USB dan nyalakan kamera.'
            : '${cameras.first.name} terdeteksi.';
      });
    } catch (e) {
      if (mounted) setState(() => _cameraResult = _clean(e));
    } finally {
      if (mounted) setState(() => _cameraBusy = false);
    }
  }

  Future<void> _testCamera() async {
    setState(() {
      _cameraBusy = true;
      _cameraResult = 'Menghubungkan Canon...';
    });
    try {
      await widget.controller.camera.connect();
      await widget.controller.camera.startLiveView();
      final frame = await widget.controller.camera.getLiveViewFrame();
      await widget.controller.camera.stopLiveView();
      if (frame == null || frame.isEmpty) {
        throw StateError('Kamera terhubung, tetapi live view belum mengirim frame.');
      }
      if (!mounted) return;
      setState(() => _cameraResult = 'Canon siap: koneksi PTP + live view berhasil.');
    } catch (e) {
      if (mounted) setState(() => _cameraResult = _clean(e));
    } finally {
      if (mounted) setState(() => _cameraBusy = false);
    }
  }

  Future<void> _discoverPrinters() async {
    setState(() {
      _printerBusy = true;
      _printerResult = 'Mencari printer IPP di jaringan...';
    });
    try {
      final printers = await widget.controller.printer.discover();
      if (!mounted) return;
      setState(() {
        _printers = printers;
        _printerResult = printers.isEmpty
            ? 'Tidak ada printer IPP ditemukan. Sambungkan Epson L8050 ke Wi-Fi yang sama atau isi IP manual.'
            : '${printers.length} printer ditemukan.';
      });
    } catch (e) {
      if (mounted) setState(() => _printerResult = _clean(e));
    } finally {
      if (mounted) setState(() => _printerBusy = false);
    }
  }

  Future<AppSettings> _savePrinterSettings({String? name}) async {
    final port = int.tryParse(_port.text.trim());
    if (port == null || port <= 0 || port > 65535) {
      throw StateError('Port printer tidak valid.');
    }
    final value = widget.controller.settings.copyWith(
      printerName: name ?? widget.controller.settings.printerName,
      printerHost: _host.text.trim(),
      printerPort: port,
      printerPath: _path.text.trim().isEmpty ? '/ipp/print' : _path.text.trim(),
      driveFolderId: _driveFolder.text.trim(),
      countdownSeconds: _countdown,
    );
    await widget.controller.updateSettings(value);
    return value;
  }

  Future<void> _selectPrinter(PrinterDevice p) async {
    _host.text = p.host;
    _port.text = '${p.port}';
    _path.text = p.path;
    await _savePrinterSettings(name: p.name);
    if (mounted) setState(() => _printerResult = '${p.name} dipilih. Tekan Test Koneksi.');
  }

  Future<void> _testPrinter() async {
    setState(() {
      _printerBusy = true;
      _printerResult = 'Menguji koneksi IPP...';
    });
    try {
      final settings = await _savePrinterSettings();
      final info = await widget.controller.printer.test(settings);
      if (!mounted) return;
      setState(() => _printerResult = '${info.model} siap. Format: ${info.formats.take(4).join(', ')}');
    } catch (e) {
      if (mounted) setState(() => _printerResult = _clean(e));
    } finally {
      if (mounted) setState(() => _printerBusy = false);
    }
  }

  Future<void> _testPrint() async {
    setState(() {
      _printerBusy = true;
      _printerResult = 'Mengirim test print 4R...';
    });
    try {
      final settings = await _savePrinterSettings();
      final data = await rootBundle.load('assets/images/template_reference.png');
      final decoded = img.decodePng(data.buffer.asUint8List());
      if (decoded == null) throw StateError('Asset test print gagal dibaca.');
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/galerima_test_print.jpg');
      await file.writeAsBytes(img.encodeJpg(decoded, quality: 95), flush: true);
      await widget.controller.printer.printFile(file, settings);
      if (mounted) setState(() => _printerResult = 'Test print diterima printer.');
    } catch (e) {
      if (mounted) setState(() => _printerResult = _clean(e));
    } finally {
      if (mounted) setState(() => _printerBusy = false);
    }
  }

  Future<void> _driveSignIn() async {
    setState(() => _driveBusy = true);
    try {
      final account = await widget.controller.drive.signIn();
      await _savePrinterSettings();
      if (!mounted) return;
      _snack(account == null ? 'Login Google dibatalkan.' : 'Google Drive login: ${account.email}');
      if (account != null) {
        await widget.controller.uploads.flush(widget.controller.settings);
      }
    } catch (e) {
      if (mounted) _snack(_clean(e));
    } finally {
      if (mounted) setState(() => _driveBusy = false);
    }
  }

  Future<void> _saveAll() async {
    try {
      await _savePrinterSettings();
      if (!mounted) return;
      _snack('Settings tersimpan.');
    } catch (e) {
      if (mounted) _snack(_clean(e));
    }
  }

  String _clean(Object e) => e.toString().replaceFirst('StateError: ', '').replaceFirst('HttpException: ', '').replaceFirst(RegExp(r'PlatformException\([^,]+,\s*'), '').split(', null, null)').first;

  void _snack(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  @override
  Widget build(BuildContext context) {
    final driveUser = widget.controller.drive.currentUser;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Photobooth Settings', style: TextStyle(fontWeight: FontWeight.w900)),
        actions: <Widget>[
          TextButton.icon(onPressed: _saveAll, icon: const Icon(Icons.save_rounded), label: const Text('SIMPAN')),
          const SizedBox(width: 10),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(22, 8, 22, 40),
        children: <Widget>[
          _section(
            icon: Icons.photo_camera_rounded,
            title: 'Canon EOS 1100D',
            subtitle: 'USB OTG / PTP',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (_cameras.isNotEmpty)
                  ..._cameras.map((d) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const CircleAvatar(child: Icon(Icons.camera_alt_rounded)),
                        title: Text(d.name, style: const TextStyle(fontWeight: FontWeight.w800)),
                        subtitle: Text('VID ${d.vendorId} • PID ${d.productId} • USB permission ${d.hasPermission ? 'OK' : 'belum'}'),
                      )),
                if (_cameraResult != null) _info(_cameraResult!),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: <Widget>[
                    OutlinedButton.icon(
                      onPressed: _cameraBusy ? null : _scanUsb,
                      icon: const Icon(Icons.usb_rounded),
                      label: const Text('SCAN USB'),
                    ),
                    FilledButton.icon(
                      onPressed: _cameraBusy ? null : _testCamera,
                      icon: _cameraBusy
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.videocam_rounded),
                      label: const Text('TEST CAMERA'),
                    ),
                  ],
                ),
                if (_usb.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 14),
                  ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    title: Text('Semua perangkat USB (${_usb.length})'),
                    children: _usb.map((d) => ListTile(
                      dense: true,
                      title: Text(d.name),
                      subtitle: Text('VID ${d.vendorId} • PID ${d.productId}'),
                    )).toList(),
                  ),
                ],
              ],
            ),
          ),
          _section(
            icon: Icons.print_rounded,
            title: 'Epson L8050',
            subtitle: 'Silent print via Wi-Fi / IPP',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: <Widget>[
                    OutlinedButton.icon(
                      onPressed: _printerBusy ? null : _discoverPrinters,
                      icon: const Icon(Icons.wifi_find_rounded),
                      label: const Text('CARI PRINTER'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _printerBusy ? null : _testPrinter,
                      icon: const Icon(Icons.check_circle_outline_rounded),
                      label: const Text('TEST KONEKSI'),
                    ),
                    FilledButton.icon(
                      onPressed: _printerBusy ? null : _testPrint,
                      icon: const Icon(Icons.print_rounded),
                      label: const Text('TEST PRINT'),
                    ),
                  ],
                ),
                if (_printers.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 12),
                  ..._printers.map((p) => Card(
                    child: ListTile(
                      leading: const Icon(Icons.print_rounded),
                      title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w800)),
                      subtitle: Text(p.endpoint),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => _selectPrinter(p),
                    ),
                  )),
                ],
                const SizedBox(height: 14),
                TextField(
                  controller: _host,
                  decoration: const InputDecoration(labelText: 'IP / hostname printer', border: OutlineInputBorder(), hintText: '192.168.1.50'),
                ),
                const SizedBox(height: 10),
                Row(
                  children: <Widget>[
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: _port,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Port', border: OutlineInputBorder()),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 4,
                      child: TextField(
                        controller: _path,
                        decoration: const InputDecoration(labelText: 'IPP path', border: OutlineInputBorder(), hintText: '/ipp/print'),
                      ),
                    ),
                  ],
                ),
                if (_printerResult != null) ...<Widget>[
                  const SizedBox(height: 12),
                  _info(_printerResult!),
                ],
                const SizedBox(height: 10),
                const Text(
                  'Catatan: pada mode full Android ini, Canon memakai kabel USB. Epson memakai Wi-Fi/IPP supaya cetak dapat berjalan tanpa dialog Android.',
                  style: TextStyle(color: Colors.black54),
                ),
              ],
            ),
          ),
          _section(
            icon: Icons.cloud_upload_rounded,
            title: 'Google Drive',
            subtitle: '6 raw JPG + 1 final JPG per sesi',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text('Akun: ${driveUser?.email ?? 'belum login'}', style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                TextField(
                  controller: _driveFolder,
                  decoration: const InputDecoration(
                    labelText: 'Parent Google Drive Folder ID',
                    border: OutlineInputBorder(),
                    hintText: 'Contoh: 1AbCdEf...',
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _driveBusy ? null : _driveSignIn,
                  icon: const Icon(Icons.login_rounded),
                  label: Text(driveUser == null ? 'LOGIN GOOGLE DRIVE' : 'GANTI / REFRESH LOGIN'),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Upload tidak menahan proses print. Jika internet mati, session tetap tersimpan lokal dan antrean dicoba lagi saat aplikasi dibuka/Settings dipakai.',
                  style: TextStyle(color: Colors.black54),
                ),
              ],
            ),
          ),
          _section(
            icon: Icons.timer_rounded,
            title: 'Sesi Foto',
            subtitle: '6 capture dengan preview + retake',
            child: Row(
              children: <Widget>[
                const Expanded(child: Text('Countdown sebelum tiap foto', style: TextStyle(fontWeight: FontWeight.w700))),
                DropdownButton<int>(
                  value: _countdown,
                  items: const <int>[3, 4, 5, 6, 7].map((v) => DropdownMenuItem<int>(value: v, child: Text('$v detik'))).toList(),
                  onChanged: (value) => setState(() => _countdown = value ?? 3),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _section({required IconData icon, required String title, required String subtitle, required Widget child}) {
    return Card(
      margin: const EdgeInsets.only(bottom: 18),
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: Colors.black.withOpacity(.08)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                CircleAvatar(backgroundColor: const Color(0xFFEAF1E8), child: Icon(icon, color: const Color(0xFF28513A))),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                    Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 20)),
                    Text(subtitle, style: const TextStyle(color: Colors.black54)),
                  ]),
                ),
              ],
            ),
            const SizedBox(height: 18),
            child,
          ],
        ),
      ),
    );
  }

  Widget _info(String text) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: const Color(0xFFF4F2EC),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(text),
      );
}
