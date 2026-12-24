import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'scanner_frame.dart';

class PetrolScanner extends StatefulWidget {
  const PetrolScanner(
      {super.key,
      required this.height,
      required this.busy,
      required this.onCode});

  final double height;
  final bool busy;
  final ValueChanged<String> onCode;

  @override
  State<PetrolScanner> createState() => _PetrolScannerState();
}

class _PetrolScannerState extends State<PetrolScanner> {
  MobileScannerController? _scanner;
  bool _cameraStartTimedOut = false;
  MobileScannerErrorCode? _error;
  Timer? _cameraStartTimer;

  void _requestCamera() {
    if (_scanner != null || widget.busy) return;
    setState(() {
      _error = null;
      _cameraStartTimedOut = false;
      _scanner = MobileScannerController(formats: const [BarcodeFormat.qrCode])
        ..addListener(_onCameraStateChanged);
    });
    _cameraStartTimer = Timer(const Duration(seconds: 15), () {
      setState(() => _cameraStartTimedOut = true);
    });
  }

  void _onCameraStateChanged() {
    final camera = _scanner!.value;
    if (camera.isStarting) return;
    if (camera.isRunning) _cameraStartTimer?.cancel();
    if (camera.error == null) return;
    _cameraStartTimer?.cancel();
    final scanner = _scanner!;
    scanner.removeListener(_onCameraStateChanged);
    setState(() {
      _error = camera.error!.errorCode;
      _scanner = null;
    });
    // Wait until the controller has finished notifying its listeners.
    scheduleMicrotask(scanner.dispose);
  }

  @override
  void dispose() {
    _cameraStartTimer?.cancel();
    _scanner?.removeListener(_onCameraStateChanged);
    _scanner?.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture cap) {
    final v = cap.barcodes
        .map((b) => b.rawValue)
        .whereType<String>()
        .where((v) => v.trim().isNotEmpty)
        .firstOrNull;
    if (v == null) return;

    widget.onCode(v);
  }

  @override
  Widget build(BuildContext context) {
    return ScannerFrame(
      height: widget.height,
      showStart: _scanner == null,
      onStart: widget.busy ? null : _requestCamera,
      denied: _error == MobileScannerErrorCode.permissionDenied,
      error: switch (_error) {
        null => null,
        MobileScannerErrorCode.permissionDenied => 'تم حظر إذن الكاميرا',
        _ => 'تعذر تشغيل الكاميرا. أعد المحاولة أو أدخل الكود يدويًا.',
      },
      preview: _scanner != null
          ? MobileScanner(
              controller: _scanner,
              onDetect: _onDetect,
              placeholderBuilder: (_) => Center(
                child: Text(
                  _cameraStartTimedOut
                      ? 'استغرق تشغيل الكاميرا وقتًا أطول من المتوقع. أعد فتح شاشة المسح أو أدخل الكود يدويًا.'
                      : 'جارٍ تشغيل الكاميرا…',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            )
          : const SizedBox.shrink(),
    );
  }
}
