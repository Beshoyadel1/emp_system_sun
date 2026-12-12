import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'attendant_fill_cubit.dart';
import 'core/petrol_api.dart';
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
          final wide = c.maxWidth >=
              1100; // desktop: two columns like the design; mobile: stacked
          final main = Column(children: [
            const _ScanCard(),
            const SizedBox(height: 24),
            if (s.customer != null) const _CustomerCard(),
          ]);
          final side = _RecentFills(fills: s.fills);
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
  const _ScanCard();
  @override
  State<_ScanCard> createState() => _ScanCardState();
}

class _ScanCardState extends State<_ScanCard> {
  final _code = TextEditingController();
  final _scanner =
      MobileScannerController(formats: const [BarcodeFormat.qrCode]);
  bool _cameraRequested = false;

  @override
  void initState() {
    super.initState();
    if (kIsWeb) {
      MobileScannerPlatform.instance
          .setWebBarcodeReader(WebBarcodeReader.zxingJs);
      MobileScannerPlatform.instance
          .setBarcodeLibraryScriptUrl('vendor/zxing/index.min.js');
    }
  }

  Widget _cameraError(BuildContext context, MobileScannerException error) {
    final denied = error.errorCode == MobileScannerErrorCode.permissionDenied;
    return Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      Text(
          denied
              ? 'اسمح باستخدام الكاميرا من إعدادات الموقع في المتصفح، ثم أعد المحاولة.'
              : 'تعذر تشغيل الكاميرا. تأكد من توصيلها وإتاحتها للمتصفح، أو أدخل الكود يدويًا.',
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white)),
      TextButton(
          onPressed: () => _scanner.start(),
          child: const Text('إعادة المحاولة')),
    ]);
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
    if (v == null || v.trim().isEmpty) return;

    context.read<AttendantFillCubit>().verify(v);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AttendantFillCubit>().state;
    final shift = s.shift!;
    return SanCard(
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
            height: 330,
            child: Stack(alignment: Alignment.center, children: [
              Container(color: SanColors.black500),
              if (s.customer != null)
                const Text('تمت قراءة بيانات العميل',
                    style: TextStyle(color: Colors.white))
              else if (kIsWeb &&
                  Uri.base.scheme != 'https' &&
                  !['localhost', '127.0.0.1', '[::1]', '::1']
                      .contains(Uri.base.host))
                const Text(
                    'افتح الموقع عبر HTTPS للسماح بالكاميرا أو أدخل الكود يدويًا.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white))
              else if (!_cameraRequested)
                FilledButton.icon(
                    onPressed: () => setState(() => _cameraRequested = true),
                    icon: const Icon(Icons.camera_alt),
                    label: const Text('تشغيل كاميرا المسح'))
              else
                MobileScanner(
                    controller: _scanner,
                    onDetect: _onDetect,
                    errorBuilder: _cameraError),
              if (s.loading)
                const CircularProgressIndicator(color: SanColors.primary),
            ]),
          ),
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
                  width: 300),
              PillButton('تحقق',
                  height: 40,
                  onPressed: () =>
                      context.read<AttendantFillCubit>().verify(_code.text)),
            ]),
      ]),
    );
  }
}

// ------------------------------------------------------------------ customer + fill form
class _CustomerCard extends StatefulWidget {
  const _CustomerCard();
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

    Widget info(String label, Widget v) => Expanded(
          child: Container(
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
                  style: const TextStyle(fontSize: 16), child: v),
            ]),
          ),
        );

    return SanCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          CircleAvatar(
              foregroundImage: customerImage(pick(c, 'USERIMAGE')),
              radius: 28,
              backgroundColor: SanColors.primary50,
              child: Text(
                  (pick(c, 'USERNAME') ?? '؟')
                          .toString()
                          .characters
                          .firstOrNull ??
                      '؟',
                  style: const TextStyle(
                      fontSize: 20, color: SanColors.primary700))),
          const SizedBox(width: 12),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (pick(c, 'PHONE') != null) Text(pick(c, 'PHONE').toString()),
              Text([pick(c, 'STATIONNAME'), pick(c, 'BRANCHNAME')]
                  .whereType<String>()
                  .join(' · ')),
              Text('${pick(c, 'USERNAME') ?? ''}',
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w500)),
              Text(
                  isDriver
                      ? '${pick(c, 'COMPANYNAME') ?? ''} · سائق'
                      : 'عميل فرد',
                  style:
                      const TextStyle(fontSize: 14, color: SanColors.black200)),
            ]),
          ),
          SanChip(
              canFill
                  ? 'مصرّح بالتعبئة'
                  : (pick(c, 'MESSAGE') ?? 'غير مصرّح').toString(),
              kind: canFill ? 'ok' : 'bad'),
          IconButton(
              onPressed: () =>
                  context.read<AttendantFillCubit>().cancelCustomer(),
              icon: const Icon(Icons.close)),
        ]),
        const SizedBox(height: 20),
        Row(children: [
          info(
              'السيارة',
              Text(
                  '${pick(c, 'PLATENO') ?? '—'} · ${pick(c, 'CARNAME') ?? ''}')),
          const SizedBox(width: 12),
          info(
              'الوقود المسموح',
              Text(allowed
                  .map((e) => pick(e as Map, 'NAME'))
                  .join('، ')
                  .ifEmpty('—'))),
          const SizedBox(width: 12),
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
                          size: 16)),
          const SizedBox(width: 12),
          info('أقصى مبلغ الآن',
              RiyalAmount(money(pick(c, 'MAXAMOUNTNOW')), size: 16)),
        ]),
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
                          decoration: _dd(),
                          items: allowed.map((e) {
                            final m = e as Map;
                            return DropdownMenuItem(
                                value: toI(pick(m, 'PROVSERVICEID')),
                                child: Text(
                                    '${pick(m, 'NAME')} · ${money(pick(m, 'PRICEPERLITER'))}'));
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
          Row(children: [
            Expanded(
              child: Text(
                p == null
                    ? ''
                    : 'سعر اللتر ${money(pick(p, 'PRICEPERLITER'))} · ${isDriver ? 'يُخصم من حصة الشركة' : 'يُخصم من محفظة العميل'}',
                style: const TextStyle(fontSize: 14, color: SanColors.black300),
              ),
            ),
            PillButton('تأكيد التعبئة',
                color: SanColors.secondary,
                height: 44,
                loading: s.submitting, onPressed: () async {
              final amount = double.tryParse(_amount.text);
              final liters = double.tryParse(_liters.text);
              if (_productId == null ||
                  ((amount ?? 0) <= 0 && (liters ?? 0) <= 0)) {
                showSanSnack(context, 'اختر نوع الوقود وأدخل المبلغ أو اللترات',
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
  const _RecentFills({required this.fills});
  final List<dynamic> fills;
  @override
  Widget build(BuildContext context) => SanCard(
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
