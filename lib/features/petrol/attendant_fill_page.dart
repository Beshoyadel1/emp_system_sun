import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'attendant_fill_cubit.dart';
import 'core/camera_startup.dart';
import 'core/petrol_api.dart';
import 'core/petrol_ui.dart';

ImageProvider? customerImage(dynamic value) {
  if (value is! String || value.isEmpty) return null;
  final uri = Uri.tryParse(value);
  if (uri?.scheme == 'https' || uri?.scheme == 'http') {
    return NetworkImage(value);
  }
  try {
    return MemoryImage(base64Decode(value.split(',').last));
  } on FormatException {
    return null;
  }
}

class AttendantFillPage extends StatefulWidget {
  const AttendantFillPage({
    super.key,
    required this.employeeId,
    this.api,
    this.sessionCubit,
  });
  final int employeeId;
  final PetrolApi? api;
  final AttendantFillCubit? sessionCubit;

  @override
  State<AttendantFillPage> createState() => _AttendantFillPageState();
}

class _AttendantFillPageState extends State<AttendantFillPage> {
  @override
  void initState() {
    super.initState();
    widget.sessionCubit?.load();
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.sessionCubit;
    return session == null
        ? BlocProvider(
            create: (_) => AttendantFillCubit(
              api: widget.api ?? PetrolApi(),
              employeeId: widget.employeeId,
            )..load(),
            child: const _FillView(),
          )
        : BlocProvider.value(value: session, child: const _FillView());
  }
}

class _FillView extends StatelessWidget {
  const _FillView();

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<AttendantFillCubit, AttendantFillState>(
      listenWhen: (a, b) => a.error != b.error,
      listener: (context, s) {
        if (s.error != null) showSanSnack(context, s.error!, error: true);
      },
      builder: (context, s) {
        if (s.loading && s.shift == null && s.customer == null) {
          return const Center(child: CircularProgressIndicator());
        }
        if (!s.hasShift && s.customer == null && s.error != null) {
          return Center(
              child: TextButton.icon(
            onPressed: context.read<AttendantFillCubit>().load,
            icon: const Icon(Icons.refresh),
            label: const Text('تعذر تحميل الوردية · إعادة المحاولة'),
          ));
        }
        if (!s.hasShift && s.customer == null) return const _OpenShiftCard();
        return LayoutBuilder(builder: (context, c) {
          final wide = c.maxWidth >= 1100;
          final padding = c.maxWidth < 600 ? 16.0 : 32.0;
          final fill = s.lastResult;
          final main = s.customer == null
              ? _ScanCard(padding: padding)
              : _CustomerCard(padding: padding);
          final side = _RecentFills(fills: s.fills, padding: padding);
          return SingleChildScrollView(
            padding: EdgeInsets.all(wide ? 32 : 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (fill != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: SanChip(
                      fill.isEmpty
                          ? 'تمت التعبئة'
                          : 'تمت التعبئة: ${money(pick(fill, 'Amount'))} ر.س · ${pick(fill, 'Liters')} لتر',
                      kind: 'ok',
                    ),
                  ),
                if (s.confirmationCancelled)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 16),
                    child: SanChip('رفض العميل التأكيد أو أُلغيت العملية.',
                        kind: 'bad'),
                  ),
                wide
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                            Expanded(flex: 930, child: main),
                            const SizedBox(width: 28),
                            Expanded(flex: 572, child: side),
                          ])
                    : Column(
                        children: [main, const SizedBox(height: 24), side]),
              ],
            ),
          );
        });
      },
    );
  }
}

// ------------------------------------------------------------------ open shift
class _OpenShiftCard extends StatefulWidget {
  const _OpenShiftCard();
  @override
  State<_OpenShiftCard> createState() => _OpenShiftCardState();
}

class _OpenShiftCardState extends State<_OpenShiftCard> {
  final _pumps = TextEditingController(text: '1,2,3,4');

  @override
  void dispose() {
    _pumps.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final loading = context.select((AttendantFillCubit c) => c.state.loading);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: SanCard(
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SanSectionHeader(
                    title: 'افتح ورديتك',
                    subtitle:
                        'لا يمكن تسجيل تعبئة لعملاء صان بدون وردية مفتوحة'),
                const SizedBox(height: 24),
                SanField(
                    label: 'المضخات التي تعمل عليها',
                    controller: _pumps,
                    hint: '1,2,3,4',
                    width: 360),
                const SizedBox(height: 24),
                PillButton('بدء الوردية',
                    color: SanColors.secondary,
                    height: 44,
                    loading: loading,
                    onPressed: () => context
                        .read<AttendantFillCubit>()
                        .openShift(pumps: _pumps.text.trim())),
              ]),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ scanner
class _ScanCard extends StatefulWidget {
  const _ScanCard({required this.padding});
  final double padding;
  @override
  State<_ScanCard> createState() => _ScanCardState();
}

class _ScanCardState extends State<_ScanCard> {
  final _code = TextEditingController();
  final _scanner = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
    cameraResolution: kIsWeb ? const Size(1280, 720) : null,
  );
  bool _cameraRequested = false;
  bool _cameraStartTimedOut = false;
  bool _cameraSetupFailed = false;
  Timer? _cameraStartTimer;

  @override
  void initState() {
    super.initState();
    _scanner.addListener(_onCameraStateChanged);
    if (kIsWeb) {
      MobileScannerPlatform.instance
          .setWebBarcodeReader(WebBarcodeReader.zxingJs);
    }
  }

  Widget _cameraMessage(String message) => Padding(
        padding: const EdgeInsets.all(16),
        child: Text(message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white)),
      );

  void _watchCameraStart() {
    _cameraStartTimer?.cancel();
    _cameraStartTimer = Timer(Duration(seconds: kIsWeb ? 25 : 15), () {
      final camera = _scanner.value;
      if (!mounted ||
          camera.isRunning ||
          (camera.error != null && !camera.isStarting)) {
        return;
      }
      setState(() => _cameraStartTimedOut = true);
    });
  }

  void _onCameraStateChanged() {
    final camera = _scanner.value;
    if (camera.isStarting || (!camera.isRunning && camera.error == null)) {
      return;
    }
    _cameraStartTimer?.cancel();
    endCameraStartup(keepPreview: camera.isRunning);
  }

  void _requestCamera() {
    final ready = beginCameraStartup();
    setState(() {
      _cameraSetupFailed = !ready;
      _cameraRequested = ready;
    });
    if (ready) _watchCameraStart();
  }

  void _retryCamera() {
    final ready = beginCameraStartup();
    setState(() {
      _cameraStartTimedOut = false;
      _cameraSetupFailed = !ready;
      if (!ready) _cameraRequested = false;
    });
    if (!ready) return;
    _watchCameraStart();
    unawaited(_scanner.start());
  }

  String get _cameraDiagnostic {
    final stage = switch (cameraStartupStage) {
      'library' => 'تحميل قارئ الـQR',
      'permission' => 'انتظار إذن الكاميرا من المتصفح',
      'request' => 'الحصول على بث الكاميرا من المتصفح',
      'fallback' => 'فتح الكاميرا بإعدادات أبسط',
      'settings' => 'تجهيز إعدادات الكاميرا',
      'preview' => 'تشغيل معاينة الفيديو',
      _ => 'تهيئة قارئ الـQR بعد تشغيل المعاينة',
    };
    final error = cameraStartupError;
    return error.isEmpty ? 'مرحلة التعليق: $stage' : '$stage ($error)';
  }

  Widget _cameraStartingMessage() => _cameraMessage(
        _cameraStartTimedOut
            ? 'استغرق تشغيل الكاميرا وقتًا أطول من المتوقع. '
                '${kIsWeb ? '$_cameraDiagnostic. حدّث الصفحة' : 'أعد فتح شاشة المسح'} أو أدخل الكود يدويًا.'
            : 'جارٍ تشغيل الكاميرا…',
      );

  Widget _cameraError(BuildContext context, MobileScannerException error) {
    if (_scanner.value.isStarting) {
      return _cameraStartingMessage();
    }
    final denied = error.errorCode == MobileScannerErrorCode.permissionDenied;
    return Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      _cameraMessage(denied
          ? 'تم حظر إذن الكاميرا'
          : 'تعذر تشغيل الكاميرا. أعد المحاولة أو أدخل الكود يدويًا.'),
      if (kIsWeb) _cameraMessage(_cameraDiagnostic),
      TextButton(
          onPressed: _retryCamera,
          style: TextButton.styleFrom(foregroundColor: Colors.white),
          child: const Text('إعادة المحاولة')),
    ]);
  }

  @override
  void dispose() {
    _cameraStartTimer?.cancel();
    _scanner.removeListener(_onCameraStateChanged);
    if (_cameraRequested) endCameraStartup();
    _scanner.dispose();
    _code.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture cap) {
    final v = cap.barcodes
        .map((b) => b.rawValue)
        .whereType<String>()
        .where((v) => v.trim().isNotEmpty)
        .firstOrNull;
    if (v == null) return;

    _verify(v);
  }

  Future<void> _verify(String code) {
    FocusScope.of(context).unfocus();
    return context.read<AttendantFillCubit>().verify(code);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AttendantFillCubit>().state;
    final shift = s.shift!;
    return SanCard(
      padding: widget.padding,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SanSectionHeader(
          title: 'مسح باركود العميل',
          subtitle:
              'الوردية مفتوحة منذ ${shortDate(pick(shift, 'STARTDATE'))} · مضخات ${pick(shift, 'PUMPS') ?? '—'}',
        ),
        const SizedBox(height: 20),
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: SizedBox(
            height: widget.padding == 16 ? 220 : 330,
            child: Stack(alignment: Alignment.center, children: [
              Container(color: SanColors.black500),
              if (kIsWeb &&
                  Uri.base.scheme != 'https' &&
                  !['localhost', '127.0.0.1', '[::1]', '::1']
                      .contains(Uri.base.host))
                _cameraMessage('المسح المباشر يتطلب فتح الموقع عبر HTTPS.')
              else if (_cameraSetupFailed)
                Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  _cameraMessage(_cameraDiagnostic),
                  TextButton(
                    onPressed: _requestCamera,
                    child: const Text('إعادة المحاولة'),
                  ),
                ])
              else if (!_cameraRequested)
                FilledButton.icon(
                    onPressed: s.loading ? null : _requestCamera,
                    style: FilledButton.styleFrom(
                      backgroundColor: SanColors.secondary,
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.camera_alt),
                    label: const Text('تشغيل كاميرا المسح'))
              else
                MobileScanner(
                    controller: _scanner,
                    onDetect: _onDetect,
                    placeholderBuilder: (_) => _cameraStartingMessage(),
                    errorBuilder: _cameraError),
            ]),
          ),
        ),
        if (_cameraRequested)
          ValueListenableBuilder<MobileScannerState>(
            valueListenable: _scanner,
            builder: (context, camera, _) {
              if (camera.isStarting ||
                  camera.error?.errorCode !=
                      MobileScannerErrorCode.permissionDenied) {
                return const SizedBox.shrink();
              }
              return const Padding(
                padding: EdgeInsets.only(top: 12),
                child: _CameraPermissionHint(),
              );
            },
          ),
        const SizedBox(height: 20),
        Wrap(
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: 12,
            runSpacing: 12,
            children: [
              SanField(
                  label: 'أو أدخل الرمز المكوّن من 6 أرقام',
                  controller: _code,
                  hint: '_ _ _ _ _ _',
                  keyboardType: TextInputType.number,
                  onSubmitted: (_) {
                    if (!s.loading) _verify(_code.text);
                  },
                  width: 300),
              PillButton('تحقق',
                  height: 40,
                  loading: s.loading,
                  onPressed: () => _verify(_code.text)),
            ]),
      ]),
    );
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

// ------------------------------------------------------------------ customer + fill form
class _CustomerCard extends StatefulWidget {
  const _CustomerCard({required this.padding});
  final double padding;
  @override
  State<_CustomerCard> createState() => _CustomerCardState();
}

class _CustomerCardState extends State<_CustomerCard> {
  String? _pump;
  String? _meterB64;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Scrollable.ensureVisible(context);
    });
  }

  Future<void> _pickMeter() async {
    try {
      final img = await ImagePicker().pickImage(
          source: ImageSource.camera, maxWidth: 1280, imageQuality: 70);
      if (img == null) return;
      final bytes = await img.readAsBytes();
      if (!mounted) return;
      setState(() => _meterB64 = base64Encode(bytes));
    } catch (_) {
      if (mounted) showSanSnack(context, 'تعذر التقاط الصورة', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AttendantFillCubit>().state;
    final c = s.customer!;
    final fuel = PetrolRequestedFuel.fromJson(c);
    final canFill = pick(c, 'CANFILL') == true;
    final allowance = pick(c, 'ALLOWANCE');
    final isDriver = toI(pick(c, 'USERTYPE')) == 3;
    final pumps = (pick(s.shift ?? {}, 'PUMPS')?.toString() ?? '')
        .split(',')
        .map((pump) => pump.trim())
        .where((pump) => pump.isNotEmpty)
        .toSet();
    final pump =
        pumps.isEmpty ? _pump : (pumps.contains(_pump) ? _pump : pumps.first);
    final busy = s.submitting || s.awaitingCustomer;

    Widget info(String label, Widget value) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
              border: Border.all(color: SanColors.black25),
              borderRadius: BorderRadius.circular(10)),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label,
                style:
                    const TextStyle(fontSize: 12, color: SanColors.black200)),
            const SizedBox(height: 4),
            DefaultTextStyle.merge(
                style: const TextStyle(fontSize: 16), child: value),
          ]),
        );

    final details = [
      info('السيارة',
          Text('${pick(c, 'PLATENO') ?? '—'} · ${pick(c, 'CARNAME') ?? ''}')),
      if (fuel.name.isNotEmpty) info('الوقود المطلوب', Text(fuel.name)),
      if (fuel.price > 0)
        info('سعر اللتر', RiyalAmount(money(fuel.price), size: 16)),
      if (fuel.amount > 0)
        info('المبلغ المطلوب', RiyalAmount(money(fuel.amount), size: 16)),
      if (fuel.liters > 0)
        info('الكمية المطلوبة', Text('${money(fuel.liters)} لتر')),
      if (isDriver && allowance is Map && pick(allowance, 'REMAINING') != null)
        info(
          'الحد المتبقي',
          toI(pick(allowance, 'LIMITTYPE')) == 2
              ? Text('${money(pick(allowance, 'REMAINING'))} لتر')
              : RiyalAmount(money(pick(allowance, 'REMAINING')), size: 16),
        ),
      if (!isDriver)
        info(
          'رصيد المحفظة',
          pick(c, 'WALLETBALANCE') == null
              ? const Text('—')
              : RiyalAmount(money(pick(c, 'WALLETBALANCE')), size: 16),
        ),
    ];
    final customerName = (pick(c, 'USERNAME') ?? '').toString();
    final station = [pick(c, 'STATIONNAME'), pick(c, 'BRANCHNAME')]
        .whereType<String>()
        .where((value) => value.isNotEmpty)
        .join(' · ');

    return SanCard(
      padding: widget.padding,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          CircleAvatar(
              foregroundImage: customerImage(pick(c, 'USERIMAGE')),
              radius: 28,
              backgroundColor: SanColors.primary50,
              child: Text(customerName.characters.firstOrNull ?? '؟',
                  style: const TextStyle(
                      fontSize: 20, color: SanColors.primary700))),
          const SizedBox(width: 12),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(customerName,
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w500)),
              Text(
                  isDriver
                      ? '${pick(c, 'COMPANYNAME') ?? ''} · سائق'
                      : 'عميل فرد',
                  style:
                      const TextStyle(fontSize: 14, color: SanColors.black200)),
              if (pick(c, 'PHONE') case final phone?)
                Text(phone.toString(), textDirection: TextDirection.ltr),
              if (station.isNotEmpty) Text(station),
            ]),
          ),
          IconButton(
              tooltip: 'إغلاق بيانات العميل',
              onPressed: busy
                  ? null
                  : () => context.read<AttendantFillCubit>().cancelCustomer(),
              icon: const Icon(Icons.close)),
        ]),
        const SizedBox(height: 12),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: SanChip(
            s.awaitingCustomer
                ? 'بانتظار تأكيد العميل'
                : canFill
                    ? 'مصرّح بالتعبئة'
                    : (pick(c, 'MESSAGE') ?? 'غير مصرّح').toString(),
            kind: !canFill ? 'bad' : (s.awaitingCustomer ? 'wait' : 'ok'),
          ),
        ),
        const SizedBox(height: 20),
        LayoutBuilder(builder: (context, constraints) {
          const gap = 12.0;
          final available = constraints.maxWidth;
          final columns = available >= 620 ? 4 : (available >= 256 ? 2 : 1);
          final width = (available - gap * (columns - 1)) / columns;
          return Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (final detail in details)
                SizedBox(width: width, child: detail),
            ],
          );
        }),
        if (s.awaitingCustomer) ...[
          const SizedBox(height: 16),
          Text(s.statusUnavailable
              ? 'تعذر التحقق من حالة التأكيد حاليًا. راجع سجل التعبئة قبل متابعة العملية.'
              : 'تم إرسال طلب التأكيد. ستظهر نتيجة العملية بعد رد العميل.'),
          if (s.statusUnavailable)
            TextButton(
              onPressed: context.read<AttendantFillCubit>().stopTracking,
              child: const Text('رجوع للمسح بعد مراجعة السجل'),
            ),
        ] else if (canFill && !fuel.isComplete) ...[
          const SizedBox(height: 16),
          const Text(
              'بيانات طلب الوقود غير مكتملة. اطلب من العميل إنشاء كود تعبئة جديد.'),
        ] else if (canFill) ...[
          const SizedBox(height: 20),
          Wrap(
            spacing: 16,
            runSpacing: 16,
            crossAxisAlignment: WrapCrossAlignment.end,
            children: [
              SizedBox(
                width: 200,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('رقم المضخة'),
                    const SizedBox(height: 8),
                    if (pumps.isNotEmpty)
                      DropdownButtonFormField<String>(
                        initialValue: pump,
                        isExpanded: true,
                        decoration: _dd(),
                        items: [
                          for (final value in pumps)
                            DropdownMenuItem(value: value, child: Text(value)),
                        ],
                        onChanged: busy
                            ? null
                            : (value) => setState(() => _pump = value),
                      )
                    else
                      TextField(
                        enabled: !busy,
                        decoration: _dd(),
                        onChanged: (value) =>
                            setState(() => _pump = value.trim()),
                      ),
                  ],
                ),
              ),
              PillButton(
                _meterB64 == null ? 'صورة عدّاد المضخة' : 'تم إرفاق الصورة ✓',
                outline: true,
                icon: Icons.photo_camera_outlined,
                height: 40,
                onPressed: busy ? null : _pickMeter,
              ),
            ],
          ),
          const Divider(height: 40, color: SanColors.black25),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: PillButton(
              'إرسال طلب التأكيد',
              color: SanColors.secondary,
              height: 44,
              loading: s.submitting,
              onPressed: (pump ?? '').isEmpty
                  ? null
                  : () => context.read<AttendantFillCubit>().confirm(
                        pumpNo: pump!,
                        meterImageBase64: _meterB64,
                      ),
            ),
          ),
        ],
      ]),
    );
  }

  InputDecoration _dd() => InputDecoration(
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(20),
            borderSide: const BorderSide(color: SanColors.black25)),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(20),
            borderSide: const BorderSide(color: SanColors.black25)),
      );
}

// ------------------------------------------------------------------ recent fills (current shift)
class _RecentFills extends StatelessWidget {
  const _RecentFills({required this.fills, required this.padding});
  final List<dynamic> fills;
  final double padding;
  @override
  Widget build(BuildContext context) => SanCard(
        padding: padding,
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SanSectionHeader(
              title: 'آخر العمليات', subtitle: 'عمليات ورديتك الحالية'),
          const SizedBox(height: 12),
          if (fills.isEmpty)
            const Padding(
                padding: EdgeInsets.all(16),
                child: Text('لا توجد عمليات بعد',
                    style: TextStyle(color: SanColors.black200))),
          for (final f in fills.take(12))
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                  border: Border.all(color: SanColors.black25),
                  borderRadius: BorderRadius.circular(10)),
              child: Row(children: [
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                            '${pick(f as Map, 'CUSTOMERNAME') ?? (toI(pick(f, 'USERTYPE')) == 1 ? 'عميل فرد' : 'سائق')}',
                            style: const TextStyle(fontSize: 14)),
                        Text(
                            '${shortDate(pick(f, 'DATE'))} · ${pick(f, 'LITERS')} لتر ${pick(f, 'FUELNAME') ?? ''}',
                            style: const TextStyle(
                                fontSize: 12, color: SanColors.black200)),
                      ]),
                ),
                if (cancelledFill(f)) const Text('ملغاة'),
                RiyalAmount(money(pick(f, 'AMOUNT'))),
              ]),
            ),
        ]),
      );
}
