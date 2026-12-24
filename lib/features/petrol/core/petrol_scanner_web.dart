import 'dart:async';
import 'dart:js_interop';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'petrol_ui.dart';
import 'scanner_frame.dart';

@JS('PetrolQrSession')
extension type _QrSession._(JSObject _) implements JSObject {
  external _QrSession(
      JSObject container, JSFunction onStatus, JSFunction onCode);
  external JSPromise<JSAny?> start();
  external void stop();
  external static JSPromise<JSString> scanImage(String url);
}

class PetrolScanner extends StatefulWidget {
  const PetrolScanner({
    super.key,
    required this.height,
    required this.busy,
    required this.onCode,
  });

  final double height;
  final bool busy;
  final ValueChanged<String> onCode;

  @override
  State<PetrolScanner> createState() => _PetrolScannerState();
}

class _PetrolScannerState extends State<PetrolScanner> {
  JSObject? _container;
  _QrSession? _session;
  String _status = 'idle';
  bool _readingImage = false;

  String? get _message => switch (_status) {
        'idle' || 'starting' || 'running' => null,
        'insecure' => 'المسح المباشر يتطلب فتح الموقع عبر HTTPS.',
        'unsupported' => 'المتصفح لا يدعم الكاميرا. جرّب Chrome أو Safari.',
        'policy' => 'إعدادات الموقع تمنع الوصول إلى الكاميرا.',
        'NotAllowedError' => 'تم حظر إذن الكاميرا',
        'NotFoundError' => 'لم يعثر المتصفح على كاميرا.',
        'NotReadableError' =>
          'تعذر فتح الكاميرا. أغلق أي تطبيق يستخدمها ثم أعد المحاولة.',
        'requestTimeout' =>
          'انتهت مهلة فتح الكاميرا. راجع إذن الكاميرا في المتصفح.',
        'preview' ||
        'previewTimeout' =>
          'تعذر تشغيل معاينة الفيديو. جرّب تصوير الرمز.',
        'reader' => 'تعذر تشغيل قارئ الرمز. حدّث الصفحة أو أدخل الكود يدويًا.',
        'ended' => 'انقطع بث الكاميرا.',
        _ => 'تعذر تشغيل الكاميرا. أعد المحاولة أو أدخل الكود يدويًا.',
      };

  void _onStatus(String status) {
    if (!mounted) return;
    setState(() {
      _status = status;
      if (status != 'running') _session = null;
    });
  }

  void _onCode(String code) {
    if (!mounted) return;
    _onStatus('idle');
    if (!widget.busy) widget.onCode(code);
  }

  Future<void> _start() async {
    if (_session != null || widget.busy || _readingImage) return;
    final container = _container;
    if (container == null) return _onStatus('unavailable');
    setState(() => _status = 'starting');
    try {
      final session = _QrSession(container, _onStatus.toJS, _onCode.toJS);
      _session = session;
      await session.start().toDart;
    } catch (_) {
      if (!mounted || _status != 'starting') return;
      _session?.stop();
      _onStatus('reader');
    }
  }

  void _stop() {
    _session?.stop();
    _onStatus('idle');
  }

  Future<void> _readImage(ImageSource source) async {
    if (_readingImage || widget.busy) return;
    _stop();
    setState(() => _readingImage = true);
    try {
      final file = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1920,
        maxHeight: 1920,
      );
      if (file == null) return;
      final code = await _QrSession.scanImage(file.path)
          .toDart
          .timeout(const Duration(seconds: 15));
      if (!mounted || widget.busy) return;
      if (code.toDart.isEmpty) throw const FormatException();
      widget.onCode(code.toDart);
    } catch (_) {
      if (mounted) {
        showSanSnack(
            context, 'تعذر قراءة الرمز. جرّب صورة أوضح أو أدخل الكود يدويًا.',
            error: true);
      }
    } finally {
      if (mounted) setState(() => _readingImage = false);
    }
  }

  @override
  void dispose() {
    _session?.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final busy = widget.busy || _readingImage;
    return Column(children: [
      ScannerFrame(
        height: widget.height,
        showStart: _session == null && !_readingImage,
        onStart: busy ? null : _start,
        denied: _status == 'NotAllowedError',
        error: _message,
        preview: Stack(alignment: Alignment.center, children: [
          Positioned.fill(
            child: HtmlElementView.fromTagName(
              tagName: 'petrol-qr-preview',
              onElementCreated: (element) => _container = element as JSObject,
            ),
          ),
          if (_status == 'starting' || _readingImage)
            Text(_readingImage ? 'جارٍ قراءة الصورة…' : 'جارٍ تشغيل الكاميرا…',
                style: const TextStyle(color: Colors.white)),
          if (_session != null)
            PositionedDirectional(
              top: 8,
              end: 8,
              child: IconButton.filled(
                tooltip: 'إيقاف الكاميرا',
                style: IconButton.styleFrom(backgroundColor: Colors.black54),
                onPressed: _stop,
                icon: const Icon(Icons.close, color: Colors.white),
              ),
            ),
        ]),
      ),
      const SizedBox(height: 8),
      Wrap(alignment: WrapAlignment.center, spacing: 12, children: [
        TextButton.icon(
          onPressed: busy ? null : () => _readImage(ImageSource.camera),
          icon: const Icon(Icons.photo_camera_outlined),
          label: const Text('تصوير الرمز'),
        ),
        TextButton.icon(
          onPressed: busy ? null : () => _readImage(ImageSource.gallery),
          icon: const Icon(Icons.image_outlined),
          label: const Text('اختيار صورة'),
        ),
      ]),
    ]);
  }
}
