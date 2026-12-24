import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import 'petrol_ui.dart';

class ScannerFrame extends StatelessWidget {
  const ScannerFrame({
    super.key,
    required this.height,
    required this.preview,
    required this.showStart,
    required this.onStart,
    required this.denied,
    this.error,
  });

  final double height;
  final Widget preview;
  final bool showStart;
  final VoidCallback? onStart;
  final bool denied;
  final String? error;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(
          height: height,
          child: ColoredBox(
            color: SanColors.black500,
            child: Stack(alignment: Alignment.center, children: [
              Positioned.fill(child: preview),
              if (showStart)
                Column(mainAxisSize: MainAxisSize.min, children: [
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(error!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white)),
                    ),
                  FilledButton.icon(
                    onPressed: onStart,
                    style: FilledButton.styleFrom(
                      backgroundColor: SanColors.secondary,
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.camera_alt),
                    label: Text(error == null
                        ? 'تشغيل كاميرا المسح'
                        : 'إعادة المحاولة'),
                  ),
                ]),
            ]),
          ),
        ),
      ),
      if (denied)
        const Padding(
          padding: EdgeInsets.only(top: 12),
          child: _CameraPermissionHint(),
        ),
    ]);
  }
}

class _CameraPermissionHint extends StatelessWidget {
  const _CameraPermissionHint();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: SanColors.dangerBg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('طريقة السماح بالكاميرا',
              style: TextStyle(fontWeight: FontWeight.w600)),
          SizedBox(height: 8),
          if (kIsWeb) ...[
            Text(
                'Chrome على أندرويد: افتح إعدادات Chrome، ثم إعدادات المواقع، ثم الكاميرا. اختر موقعنا من قائمة المواقع المحظورة واضغط «سماح».'),
            SizedBox(height: 8),
            Text(
                'Safari على آيفون أو آيباد: افتح قائمة الصفحة بجانب العنوان، ثم إعدادات الموقع، ثم الكاميرا، واختر «سماح».'),
            SizedBox(height: 8),
            Text(
                'على الكمبيوتر، افتح إعدادات الموقع بجانب العنوان أو من قائمة المتصفح، واسمح بالكاميرا.'),
            SizedBox(height: 8),
          ],
          Text(kIsWeb
              ? 'لو الحظر من إعدادات الجهاز، فعّل إذن الكاميرا للمتصفح. ارجع للصفحة واضغط «إعادة المحاولة».'
              : 'افتح إعدادات الجهاز واسمح لهذا التطبيق باستخدام الكاميرا. ارجع للصفحة واضغط «إعادة المحاولة».'),
        ],
      ),
    );
  }
}
