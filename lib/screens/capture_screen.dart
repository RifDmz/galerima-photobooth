import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../models/session_record.dart';
import '../services/app_controller.dart';
import 'processing_screen.dart';

class CaptureScreen extends StatefulWidget {
  const CaptureScreen({
    super.key,
    required this.controller,
    required this.session,
  });

  final AppController controller;
  final SessionRecord session;

  @override
  State<CaptureScreen> createState() => _CaptureScreenState();
}

class _CaptureScreenState extends State<CaptureScreen> {
  int _index = 1;
  int? _countdown;
  Uint8List? _liveFrame;
  String? _previewPath;
  Timer? _liveTimer;
  bool _frameBusy = false;
  bool _capturing = false;
  bool _countdownRunning = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  Future<void> _prepare() async {
    try {
      await widget.controller.camera.startLiveView();
      _liveTimer = Timer.periodic(const Duration(milliseconds: 280), (_) => _pollFrame());
      await Future<void>.delayed(const Duration(milliseconds: 900));
      if (mounted) _startCountdown();
    } catch (e) {
      if (mounted) setState(() => _error = _clean(e));
    }
  }

  Future<void> _pollFrame() async {
    if (_frameBusy || _previewPath != null || _capturing || !mounted) return;
    _frameBusy = true;
    try {
      final bytes = await widget.controller.camera.getLiveViewFrame();
      if (bytes != null && bytes.isNotEmpty && mounted) {
        setState(() => _liveFrame = bytes);
      }
    } catch (_) {
      // A transient frame failure is expected while the DSLR is busy.
    } finally {
      _frameBusy = false;
    }
  }

  Future<void> _startCountdown() async {
    if (_countdownRunning || _capturing || _previewPath != null) return;
    _countdownRunning = true;
    try {
      final seconds = widget.controller.settings.countdownSeconds.clamp(1, 10) as int;
      for (var value = seconds; value >= 1; value--) {
        if (!mounted || _previewPath != null) return;
        setState(() => _countdown = value);
        await Future<void>.delayed(const Duration(seconds: 1));
      }
      if (!mounted || _previewPath != null) return;
      setState(() => _countdown = null);
      await _capture();
    } finally {
      _countdownRunning = false;
      if (mounted && _previewPath == null) setState(() => _countdown = null);
    }
  }

  Future<void> _capture() async {
    if (_capturing) return;
    setState(() {
      _capturing = true;
      _error = null;
    });
    try {
      final path = widget.controller.sessions.acceptedPhotoPath(widget.session, _index);
      await widget.controller.camera.capturePhoto(path);
      if (!mounted) return;
      setState(() => _previewPath = path);
    } catch (e) {
      if (mounted) setState(() => _error = _clean(e));
    } finally {
      if (mounted) setState(() => _capturing = false);
    }
  }

  Future<void> _recoverCapture() async {
    if (_capturing || _countdownRunning) return;
    setState(() {
      _error = null;
      _liveFrame = null;
    });
    try {
      if (!await widget.controller.camera.isConnected()) {
        await widget.controller.camera.connect();
      }
      await widget.controller.camera.startLiveView();
      await Future<void>.delayed(const Duration(milliseconds: 650));
      if (mounted) await _startCountdown();
    } catch (e) {
      if (mounted) setState(() => _error = _clean(e));
    }
  }

  Future<void> _retake() async {
    final path = _previewPath;
    if (path != null) {
      final file = File(path);
      if (await file.exists()) await file.delete();
    }
    if (!mounted) return;
    setState(() {
      _previewPath = null;
      _error = null;
    });
    await Future<void>.delayed(const Duration(milliseconds: 550));
    if (mounted) _startCountdown();
  }

  Future<void> _next() async {
    if (_previewPath == null) return;
    if (_index < 6) {
      setState(() {
        _index += 1;
        _previewPath = null;
      });
      await Future<void>.delayed(const Duration(milliseconds: 650));
      if (mounted) _startCountdown();
      return;
    }

    _liveTimer?.cancel();
    try {
      await widget.controller.camera.stopLiveView();
    } catch (_) {}
    widget.session.completedAt = DateTime.now();
    await widget.controller.sessions.saveMetadata(widget.session);
    if (!mounted) return;
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => ProcessingScreen(
          controller: widget.controller,
          session: widget.session,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _liveTimer?.cancel();
    super.dispose();
  }

  String _clean(Object e) => e.toString().replaceFirst('StateError: ', '').replaceFirst(RegExp(r'PlatformException\([^,]+,\s*'), '').split(', null, null)').first;

  @override
  Widget build(BuildContext context) {
    final preview = _previewPath;
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: const Color(0xFF171815),
        body: SafeArea(
          child: Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 18, 22, 14),
                child: Row(
                  children: <Widget>[
                    Text(
                      'FOTO $_index / 6',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 24,
                        letterSpacing: 1,
                      ),
                    ),
                    const Spacer(),
                    ...List<Widget>.generate(6, (i) {
                      final active = i + 1 <= _index;
                      return Container(
                        width: 12,
                        height: 12,
                        margin: const EdgeInsets.only(left: 7),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: active ? const Color(0xFFF3A1A1) : Colors.white24,
                        ),
                      );
                    }),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(28),
                    child: ColoredBox(
                      color: Colors.black,
                      child: Stack(
                        fit: StackFit.expand,
                        children: <Widget>[
                          if (preview != null)
                            Image.file(File(preview), fit: BoxFit.cover)
                          else if (_liveFrame != null)
                            Image.memory(_liveFrame!, fit: BoxFit.cover, gaplessPlayback: true)
                          else
                            const Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  CircularProgressIndicator(color: Colors.white),
                                  SizedBox(height: 16),
                                  Text('Menunggu live view Canon...', style: TextStyle(color: Colors.white70)),
                                ],
                              ),
                            ),
                          if (_countdown != null)
                            ColoredBox(
                              color: Colors.black38,
                              child: Center(
                                child: Text(
                                  '$_countdown',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 150,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                            ),
                          if (_capturing)
                            const ColoredBox(
                              color: Colors.black45,
                              child: Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    Icon(Icons.camera_alt_rounded, color: Colors.white, size: 70),
                                    SizedBox(height: 16),
                                    Text('MENGAMBIL FOTO...', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 22)),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFF5D2E2B),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(_error!, style: const TextStyle(color: Colors.white)),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
                child: preview == null
                    ? SizedBox(
                        height: 72,
                        child: _error == null
                            ? Center(
                                child: Text(
                                  _capturing ? 'Tetap lihat ke kamera 📸' : 'Siap ya... foto diambil otomatis',
                                  style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w700, fontSize: 18),
                                ),
                              )
                            : Center(
                                child: FilledButton.icon(
                                  onPressed: (_capturing || _countdownRunning) ? null : _recoverCapture,
                                  icon: const Icon(Icons.refresh_rounded),
                                  label: const Text('COBA KAMERA LAGI'),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: const Color(0xFFF19A9E),
                                    foregroundColor: const Color(0xFF3F2929),
                                  ),
                                ),
                              ),
                      )
                    : Row(
                        children: <Widget>[
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _retake,
                              icon: const Icon(Icons.replay_rounded),
                              label: const Text('AMBIL ULANG'),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size.fromHeight(66),
                                foregroundColor: Colors.white,
                                side: const BorderSide(color: Colors.white54),
                                textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: _next,
                              icon: Icon(_index == 6 ? Icons.check_rounded : Icons.arrow_forward_rounded),
                              label: Text(_index == 6 ? 'SELESAI' : 'LANJUT'),
                              style: FilledButton.styleFrom(
                                minimumSize: const Size.fromHeight(66),
                                backgroundColor: const Color(0xFFF19A9E),
                                foregroundColor: const Color(0xFF3F2929),
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
