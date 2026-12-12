import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'attendant_fill_cubit.dart';
import 'core/petrol_api.dart';
import 'core/petrol_qr_image_stub.dart'
    if (dart.library.js_interop) 'core/petrol_qr_image_web.dart';
import 'core/petrol_ui.dart';

ImageProvider? customerImage(dynamic value) {
  if (value is! String || value.isEmpty) return null;
  final uri = Uri.tryParse(value);
  if (uri?.scheme == 'https' || uri?.scheme == 'http')
    return NetworkImage(value);
  try {
    return MemoryImage(base64Decode(value.split(',').last));
  } on FormatException {
    return null;
  }
}

class AttendantFillPage extends StatelessWidget {
  const AttendantFillPage({super.key, required this.employeeId, this.api});
  final int employeeId;
  final PetrolApi? api;

  @override
  Widget build(BuildContext context) => BlocProvider(
        create: (_) =>
            AttendantFillCubit(api: api ?? PetrolApi(), employeeId: employeeId)
              ..load(),
        child: const _FillView(),
      );
}

class _FillView extends StatelessWidget {
  const _FillView();

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<AttendantFillCubit, AttendantFillState>(
      listenWhen: (a, b) => a.error != b.error || a.lastResult != b.lastResult,
      listener: (context, s) {
        if (s.error != null) showSanSnack(context, s.error!, error: true);
        if (s.lastResult != null) {
          showSanSnack(context,
              'تمت التعبئة: ${money(pick(s.lastResult!, 'Amount'))} · ${pick(s.lastResult!, 'Liters')} لتر');
        }
      },
      builder: (context, s) {
        if (s.loading && s.shift == null && s.customer == null)
          return const Center(child: CircularProgressIndicator());
        if (!s.hasShift && s.error != null) {
          return Center(
              child: TextButton.icon(
            onPressed: context.read<AttendantFillCubit>().load,
            icon: const Icon(Icons.refresh),
            label: const Text('تعذر تحميل الوردية · إعادة المحاولة'),
          ));
        }
        if (!s.hasShift) return const _OpenShiftCard();
        return LayoutBuilder(builder: (context, c) {
          final wide = c.maxWidth >= 1100;
          final padding = c.maxWidth < 600 ? 16.0 : 32.0;
          final main = s.customer == null
              ? _ScanCard(padding: padding)
              : _CustomerCard(padding: padding);
          final side = _RecentFills(fills: s.fills, padding: padding);
          return SingleChildScrollView(
            padding: EdgeInsets.all(wide ? 32 : 16),
            child: wide
                ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(flex: 930, child: main),
                    const SizedBox(width: 28),
                    Expanded(flex: 572, child: side),
                  ])
                : Column(children: [main, const SizedBox(height: 24), side]),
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
  bool _readingImage = false;

  @override
  void initState() {
    super.initState();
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

  Widget _cameraError(BuildContext context, MobileScannerException error) {
    if (_scanner.value.isStarting) {
      return _cameraMessage('جارٍ تشغيل الكاميرا…');
    }
    final denied = error.errorCode == MobileScannerErrorCode.permissionDenied;
    return Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      _cameraMessage(denied
          ? 'تم حظر إذن الكاميرا'
          : 'تعذر تشغيل الكاميرا. أعد المحاولة أو أدخل الكود يدويًا.'),
      TextButton(
          onPressed: () => _scanner.start(),
          style: TextButton.styleFrom(foregroundColor: Colors.white),
          child: const Text('إعادة المحاولة')),
    ]);
  }

  Future<void> _scanImage() async {
    setState(() => _readingImage = true);
    try {
      final image = await ImagePicker().pickImage(source: ImageSource.camera);
      if (!mounted || image == null) return;
      final code = await decodePetrolQrImage(image);
      if (!mounted) return;
      if (code == null || code.trim().isEmpty) {
        showSanSnack(context, 'لم يظهر رمز QR واضح في الصورة.', error: true);
        return;
      }
      await _verify(code);
    } catch (_) {
      if (mounted) {
        showSanSnack(context, 'تعذرت قراءة رمز QR من الصورة.', error: true);
      }
    } finally {
      if (mounted) setState(() => _readingImage = false);
    }
  }

  @override
  void dispose() {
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
    if (v == null || _readingImage) return;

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
              else if (!_cameraRequested)
                FilledButton.icon(
                    onPressed: s.loading || _readingImage
                        ? null
                        : () => setState(() => _cameraRequested = true),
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
                    placeholderBuilder: (_) =>
                        _cameraMessage('جارٍ تشغيل الكاميرا…'),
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
        if (kIsWeb) ...[
          const SizedBox(height: 12),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: PillButton('قراءة QR من صورة',
                outline: true,
                color: SanColors.secondary,
                icon: Icons.add_a_photo_outlined,
                height: 40,
                loading: _readingImage,
                onPressed: s.loading ? null : _scanImage),
          ),
        ],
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
                    if (!s.loading && !_readingImage) _verify(_code.text);
                  },
                  width: 300),
              PillButton('تحقق',
                  height: 40,
                  loading: s.loading && !_readingImage,
                  onPressed: _readingImage ? null : () => _verify(_code.text)),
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
  final _amount = TextEditingController();
  final _liters = TextEditingController();
  String? _pump;
  int? _productId;
  String? _meterB64;
  bool _syncing = false;
  bool _enteredLiters = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Scrollable.ensureVisible(context);
    });
  }

  @override
  void dispose() {
    _amount.dispose();
    _liters.dispose();
    super.dispose();
  }

  Map<String, dynamic>? _product(List products) => products
      .cast<Map>()
      .map((e) => Map<String, dynamic>.from(e))
      .where((p) => toI(pick(p, 'PROVSERVICEID')) == _productId)
      .firstOrNull;

  void _fromAmount(List products) {
    if (_syncing) return;
    final p = _product(products);
    final price = p == null ? 0 : toD(pick(p, 'PRICEPERLITER'));
    _enteredLiters = false;
    final a = double.tryParse(_amount.text) ?? 0;
    _syncing = true;
    _liters.text = price > 0 && a > 0 ? (a / price).toStringAsFixed(2) : '';
    _syncing = false;
  }

  void _fromLiters(List products) {
    if (_syncing) return;
    final p = _product(products);
    final price = p == null ? 0 : toD(pick(p, 'PRICEPERLITER'));
    _enteredLiters = true;
    final l = double.tryParse(_liters.text) ?? 0;
    _syncing = true;
    _amount.text = price > 0 && l > 0 ? (l * price).toStringAsFixed(2) : '';
    _syncing = false;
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
    final products = List<dynamic>.from(pick(c, 'PRODUCTS') ?? const []);
    final allowed =
        products.where((p) => pick(p as Map, 'ISALLOWED') == true).toList();
    _productId ??= allowed.isNotEmpty
        ? toI(pick(allowed.first as Map, 'PROVSERVICEID'))
        : null;
    final canFill = pick(c, 'CANFILL') == true;
    final allowance = pick(c, 'ALLOWANCE') as Map?;
    final isDriver = toI(pick(c, 'USERTYPE')) == 3;
    final pumps = (pick(s.shift!, 'PUMPS')?.toString() ?? '1,2,3,4')
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    _pump ??= pumps.isNotEmpty ? pumps.first : null;
    final p = _product(products);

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
      info(
        'الوقود المسموح',
        Text(
            allowed.map((e) => pick(e as Map, 'NAME')).join('، ').ifEmpty('—')),
      ),
      info(
        isDriver ? 'الحد المتبقي' : 'رصيد المحفظة',
        isDriver && allowance == null
            ? const Text('—')
            : isDriver && toI(pick(allowance ?? {}, 'LIMITTYPE')) == 2
                ? Text('${money(pick(allowance!, 'REMAINING'))} لتر')
                : RiyalAmount(
                    money(isDriver
                        ? pick(allowance ?? {}, 'REMAINING')
                        : pick(c, 'WALLETBALANCE')),
                    size: 16),
      ),
      info('أقصى مبلغ الآن',
          RiyalAmount(money(pick(c, 'MAXAMOUNTNOW')), size: 16)),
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
              onPressed: s.submitting
                  ? null
                  : () => context.read<AttendantFillCubit>().cancelCustomer(),
              icon: const Icon(Icons.close)),
        ]),
        const SizedBox(height: 12),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: SanChip(
            canFill
                ? 'مصرّح بالتعبئة'
                : (pick(c, 'MESSAGE') ?? 'غير مصرّح').toString(),
            kind: canFill ? 'ok' : 'bad',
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
        if (canFill) ...[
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
                        const Text('نوع الوقود',
                            style: TextStyle(fontSize: 14)),
                        const SizedBox(height: 8),
                        DropdownButtonFormField<int>(
                          value: _productId,
                          isDense: true,
                          isExpanded: true,
                          decoration: _dd(),
                          items: allowed.map((e) {
                            final m = e as Map;
                            return DropdownMenuItem(
                                value: toI(pick(m, 'PROVSERVICEID')),
                                child: Text(
                                    '${pick(m, 'NAME')} · ${money(pick(m, 'PRICEPERLITER'))}',
                                    overflow: TextOverflow.ellipsis));
                          }).toList(),
                          onChanged: (v) => setState(() {
                            _productId = v;
                            _fromAmount(products);
                          }),
                        ),
                      ]),
                ),
                SanField(
                    label: 'المبلغ',
                    controller: _amount,
                    suffix: 'ر.س',
                    width: 200,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => _fromAmount(products)),
                SanField(
                    label: 'أو اللترات',
                    controller: _liters,
                    suffix: 'لتر',
                    width: 200,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => _fromLiters(products)),
                SizedBox(
                  width: 200,
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('رقم المضخة',
                            style: TextStyle(fontSize: 14)),
                        const SizedBox(height: 8),
                        DropdownButtonFormField<String>(
                          value: _pump,
                          isDense: true,
                          isExpanded: true,
                          decoration: _dd(),
                          items: pumps
                              .map((e) =>
                                  DropdownMenuItem(value: e, child: Text(e)))
                              .toList(),
                          onChanged: (v) => setState(() => _pump = v),
                        ),
                      ]),
                ),
                PillButton(
                    _meterB64 == null
                        ? 'صورة عدّاد المضخة'
                        : 'تم إرفاق الصورة ✓',
                    outline: true,
                    icon: Icons.photo_camera_outlined,
                    height: 40,
                    onPressed: _pickMeter),
              ]),
          const Divider(height: 40, color: SanColors.black25),
          Wrap(
              spacing: 16,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (p != null)
                  Text(
                    'سعر اللتر ${money(pick(p, 'PRICEPERLITER'))} · ${isDriver ? 'يُخصم من حصة الشركة' : 'يُخصم من محفظة العميل'}',
                    style: const TextStyle(
                        fontSize: 14, color: SanColors.black300),
                  ),
                PillButton('تأكيد التعبئة',
                    color: SanColors.secondary,
                    height: 44,
                    loading: s.submitting, onPressed: () async {
                  final amount = double.tryParse(_amount.text);
                  final liters = double.tryParse(_liters.text);
                  if (_productId == null ||
                      ((amount ?? 0) <= 0 && (liters ?? 0) <= 0)) {
                    showSanSnack(
                        context, 'اختر نوع الوقود وأدخل المبلغ أو اللترات',
                        error: true);
                    return;
                  }
                  if ((amount ?? 0) > toD(pick(c, 'MAXAMOUNTNOW')) + 0.009) {
                    showSanSnack(context, 'المبلغ أكبر من الحد المسموح',
                        error: true);
                    return;
                  }
                  await context.read<AttendantFillCubit>().confirm(
                      provServiceId: _productId!,
                      amount: _enteredLiters ? null : amount,
                      liters: _enteredLiters ? liters : null,
                      pumpNo: _pump,
                      meterImageBase64: _meterB64);
                }),
              ]),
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

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}
