import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../models/session_record.dart';
import '../services/app_controller.dart';
import 'success_screen.dart';

class ProcessingScreen extends StatefulWidget {
  const ProcessingScreen({
    super.key,
    required this.controller,
    required this.session,
  });

  final AppController controller;
  final SessionRecord session;

  @override
  State<ProcessingScreen> createState() => _ProcessingScreenState();
}

class _ProcessingScreenState extends State<ProcessingScreen> {
  String _stage = 'Menyusun 6 foto ke template...';
  File? _finalFile;
  String? _error;
  bool _printing = false;
  bool _processing = false;

  @override
  void initState() {
    super.initState();
    _process();
  }

  Future<void> _process() async {
    if (_processing) return;
    setState(() {
      _processing = true;
      _error = null;
      _stage = 'Menyusun 6 foto ke template...';
    });
    try {
      final finalFile = await widget.controller.composer.compose(widget.session);
      if (!mounted) return;
      setState(() {
        _finalFile = finalFile;
        _stage = 'Mengirim hasil ke Epson L8050...';
      });
      unawaited(widget.controller.uploads.enqueueAndTry(widget.session, widget.controller.settings));
      await _print(finalFile);
    } catch (e) {
      if (mounted) setState(() => _error = _clean(e));
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  Future<void> _print(File file) async {
    if (_printing) return;
    setState(() {
      _printing = true;
      _error = null;
      _stage = 'Mencetak foto...';
    });
    try {
      await widget.controller.printer.printFile(file, widget.controller.settings);
      widget.session.printStatus = 'printed';
      await widget.controller.sessions.saveMetadata(widget.session);
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => SuccessScreen(
            controller: widget.controller,
            session: widget.session,
            finalFile: file,
          ),
        ),
      );
    } catch (e) {
      widget.session.printStatus = 'failed';
      await widget.controller.sessions.saveMetadata(widget.session);
      if (mounted) setState(() => _error = _clean(e));
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }

  String _clean(Object e) => e.toString().replaceFirst('StateError: ', '').replaceFirst('HttpException: ', '');

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              children: <Widget>[
                const Spacer(),
                if (_finalFile == null)
                  const SizedBox(
                    width: 86,
                    height: 86,
                    child: CircularProgressIndicator(strokeWidth: 8),
                  )
                else
                  Expanded(
                    flex: 7,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(24),
                      child: Image.file(_finalFile!, fit: BoxFit.contain),
                    ),
                  ),
                const SizedBox(height: 24),
                Text(
                  _stage,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 25),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Softfile tetap disimpan lokal dan akan diunggah ke Google Drive di background.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.black54, fontSize: 16),
                ),
                if (_error != null) ...<Widget>[
                  const SizedBox(height: 24),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFE7E3),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF8C332D), fontWeight: FontWeight.w700)),
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: _finalFile == null
                        ? (_processing ? null : _process)
                        : (_printing ? null : () => _print(_finalFile!)),
                    icon: Icon(_finalFile == null ? Icons.refresh_rounded : Icons.print_rounded),
                    label: Text(_finalFile == null ? 'COBA PROSES LAGI' : 'COBA PRINT LAGI'),
                  ),
                ],
                const Spacer(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
