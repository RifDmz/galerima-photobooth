import 'package:flutter/material.dart';

import '../services/app_controller.dart';
import '../widgets/status_chip.dart';
import '../widgets/wedding_background.dart';
import 'capture_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _starting = false;

  Future<void> _start() async {
    if (_starting) return;
    setState(() => _starting = true);
    try {
      await widget.controller.camera.connect();
      final cameraOk = await widget.controller.camera.isConnected();
      if (!cameraOk) throw StateError('Canon EOS 1100D belum terhubung.');
      await widget.controller.printer.test(widget.controller.settings);
      final session = await widget.controller.sessions.createSession();
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => CaptureScreen(
            controller: widget.controller,
            session: session,
          ),
        ),
      );
      await widget.controller.refreshHardwareStatus();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_message(e)),
          duration: const Duration(seconds: 6),
        ),
      );
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  String _message(Object e) => e.toString().replaceFirst('StateError: ', '').replaceFirst('PlatformException(', '');

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final c = widget.controller;
        return Scaffold(
          body: WeddingBackground(
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 18, 24, 28),
                child: Column(
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: <Widget>[
                              StatusChip(
                                icon: Icons.photo_camera_outlined,
                                label: c.cameraName ?? 'Canon belum terdeteksi',
                                ok: c.cameraName != null,
                              ),
                              StatusChip(
                                icon: Icons.print_outlined,
                                label: c.printerStatusText ?? 'Printer belum diset',
                                ok: c.printerReachable,
                              ),
                            ],
                          ),
                        ),
                        IconButton.filledTonal(
                          tooltip: 'Settings',
                          onPressed: () async {
                            await Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => SettingsScreen(controller: c),
                              ),
                            );
                            await c.refreshHardwareStatus();
                          },
                          icon: const Icon(Icons.settings_rounded, size: 30),
                          style: IconButton.styleFrom(
                            minimumSize: const Size(60, 60),
                            backgroundColor: Colors.white.withOpacity(.88),
                          ),
                        ),
                      ],
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 34, vertical: 34),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(.83),
                        borderRadius: BorderRadius.circular(38),
                        border: Border.all(color: const Color(0xFF6E8B59).withOpacity(.2)),
                        boxShadow: const <BoxShadow>[
                          BoxShadow(
                            blurRadius: 30,
                            offset: Offset(0, 12),
                            color: Color(0x16000000),
                          ),
                        ],
                      ),
                      child: Column(
                        children: <Widget>[
                          const Text(
                            'ASEP  &  ANGGUN',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Color(0xFF45613B),
                              fontWeight: FontWeight.w900,
                              fontSize: 22,
                              letterSpacing: 3,
                            ),
                          ),
                          const SizedBox(height: 13),
                          const Text(
                            'RECEIPT\nPHOTOBOOTH',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              height: .9,
                              fontWeight: FontWeight.w900,
                              fontSize: 54,
                              letterSpacing: -2,
                              color: Color(0xFF28513A),
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            '27 SEPTEMBER 2026  •  BY GALERIMA',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Color(0xFF7D5F60),
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.2,
                            ),
                          ),
                          const SizedBox(height: 32),
                          FilledButton.icon(
                            onPressed: _starting ? null : _start,
                            icon: _starting
                                ? const SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(strokeWidth: 2.5),
                                  )
                                : const Icon(Icons.camera_alt_rounded),
                            label: Text(_starting ? 'MENYIAPKAN...' : 'MULAI FOTO'),
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 20),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    const Text(
                      '6 foto • preview setiap sesi • retake bebas sebelum lanjut',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Color(0xFF6D6A64), fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
