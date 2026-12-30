import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../models/session_record.dart';
import '../services/app_controller.dart';

class SuccessScreen extends StatefulWidget {
  const SuccessScreen({
    super.key,
    required this.controller,
    required this.session,
    required this.finalFile,
  });

  final AppController controller;
  final SessionRecord session;
  final File finalFile;

  @override
  State<SuccessScreen> createState() => _SuccessScreenState();
}

class _SuccessScreenState extends State<SuccessScreen> {
  int _seconds = 6;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) async {
      if (!mounted) return;
      if (_seconds <= 1) {
        _timer?.cancel();
        try {
          await widget.controller.camera.disconnect();
        } catch (_) {}
        if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
      } else {
        setState(() => _seconds -= 1);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(30),
            child: Column(
              children: <Widget>[
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(28),
                    child: Image.file(widget.finalFile, fit: BoxFit.contain),
                  ),
                ),
                const SizedBox(height: 22),
                const Icon(Icons.favorite_rounded, size: 48, color: Color(0xFFF19A9E)),
                const SizedBox(height: 8),
                const Text(
                  'SELESAI!',
                  style: TextStyle(fontSize: 34, fontWeight: FontWeight.w900, color: Color(0xFF28513A)),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Foto sedang keluar dari printer. Terima kasih sudah ikut mengabadikan momen Asep & Anggun.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 17, color: Colors.black54),
                ),
                const SizedBox(height: 14),
                Text(
                  'Kembali ke halaman awal dalam $_seconds detik',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
