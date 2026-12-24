// Employees portal › "ورديتي": San customers statement of the open shift + cash reconciliation + close.
// Cash due = meters total − San statement − card/network payments.
import 'package:flutter/material.dart';

import 'core/petrol_api.dart';
import 'attendant_history_page.dart';
import 'core/petrol_ui.dart';

class AttendantShiftPage extends StatefulWidget {
  const AttendantShiftPage(
      {super.key, required this.employeeId, this.canCancel = false, this.api});
  final int employeeId;
  final bool canCancel;
  final PetrolApi? api;
  @override
  State<AttendantShiftPage> createState() => _AttendantShiftPageState();
}

class _AttendantShiftPageState extends State<AttendantShiftPage> {
  late final PetrolApi _api = widget.api ?? PetrolApi();
  Map<String, dynamic>? _shift;
  List<dynamic> _fills = [];
  bool _loadFailed = false;
  bool _loading = true, _closing = false;
  final _meters = TextEditingController(),
      _cards = TextEditingController(),
      _cash = TextEditingController(),
      _notes = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
    for (final c in [_meters, _cards, _cash]) {
      c.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    for (final controller in [_meters, _cards, _cash, _notes]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final r = await _api.getCurrentShift(widget.employeeId);
      if (!mounted) return;
      _loadFailed = false;
      final s = r['shift'] ?? r['Shift'];
      setState(() {
        _shift = s == null ? null : Map<String, dynamic>.from(s);
        _fills = List<dynamic>.from(r['fills'] ?? r['Fills'] ?? const []);
      });
    } catch (e) {
      _loadFailed = true;
      if (mounted) showSanSnack(context, e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  double get _sanTotal => _fills
      .where((f) => !cancelledFill(f as Map))
      .fold(0.0, (a, f) => a + toD(pick(f as Map, 'AMOUNT')));
  double get _cashDue =>
      (double.tryParse(_meters.text) ?? 0) -
      _sanTotal -
      (double.tryParse(_cards.text) ?? 0);
  double get _diff => (double.tryParse(_cash.text) ?? 0) - _cashDue;

  Future<void> _close() async {
    if (_closing || _shift == null) return;
    final meters = double.tryParse(_meters.text),
        cards = double.tryParse(_cards.text),
        cash = double.tryParse(_cash.text);
    if (meters == null || cards == null || cash == null) {
      showSanSnack(
          context, 'أدخل قراءة العدادات ومدفوعات الشبكة والنقد المسلَّم',
          error: true);
      return;
    }
    setState(() => _closing = true);
    try {
      await _api.closeShift(
          shiftId: toI(pick(_shift!, 'ID')),
          employeeId: widget.employeeId,
          meterTotal: meters,
          cardPayments: cards,
          cashDelivered: cash,
          notes: _notes.text);
      if (!mounted) return;
      showSanSnack(
          context, 'تم إغلاق الوردية وإرسال الكشف لصاحب المحطة للاعتماد');
      _meters.clear();
      _cards.clear();
      _cash.clear();
      _notes.clear();
      await _load();
    } catch (e) {
      if (mounted) showSanSnack(context, e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _closing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_loadFailed) {
      return Center(
          child: TextButton.icon(
              onPressed: _load,
              icon: const Icon(Icons.refresh),
              label: const Text('تعذر تحميل الوردية · إعادة المحاولة')));
    }
    if (_shift == null) {
      return const Center(
          child: Text('لا توجد وردية مفتوحة. افتح ورديتك من صفحة تعبئة الوقود.',
              style: TextStyle(color: SanColors.black300)));
    }
    final statement = SanCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SanSectionHeader(
          title: 'كشف عملاء صان للوردية',
          subtitle:
              'منذ ${shortDate(pick(_shift!, 'STARTDATE'))} · ${_fills.length} عملية',
        ),
        const SizedBox(height: 24),
        for (final f in _fills)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: BoxRow(cells: [
              BoxCell(
                  label: 'العميل',
                  value: Text('${pick(f as Map, 'CUSTOMERNAME') ?? '—'}'),
                  avatar: '${pick(f, 'CUSTOMERNAME') ?? '؟'}'
                          .characters
                          .firstOrNull ??
                      '؟',
                  width: 180),
              BoxCell(
                  label: 'الوقت',
                  value: Text(shortDate(pick(f, 'DATE'))),
                  width: 170),
              BoxCell(
                  label: 'التعبئة',
                  value: Text(
                      '${pick(f, 'LITERS')} لتر ${pick(f, 'FUELNAME') ?? ''} · مضخة ${pick(f, 'PUMPNO') ?? '—'}'),
                  width: 220),
              BoxCell(
                  label: 'المبلغ',
                  value: RiyalAmount(money(pick(f, 'AMOUNT'))),
                  width: 110),
            ], actions: [
              FillAction(
                  row: f,
                  employeeId: widget.employeeId,
                  canCancel: widget.canCancel,
                  shiftStatus: pick(_shift!, 'STATUS'),
                  api: _api,
                  onChanged: _load)
            ]),
          ),
      ]),
    );

    final diff = _diff;
    final recon = SanCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const SanSectionHeader(
            title: 'إغلاق الوردية', subtitle: 'المطابقة النقدية'),
        const SizedBox(height: 24),
        SanField(
            label: 'قراءة العدادات (إجمالي المبيعات)',
            controller: _meters,
            suffix: 'ر.س',
            width: 508,
            keyboardType: const TextInputType.numberWithOptions(decimal: true)),
        const SizedBox(height: 16),
        SanField(
            label: 'مدفوعات الشبكة / البطاقات',
            controller: _cards,
            suffix: 'ر.س',
            width: 508,
            keyboardType: const TextInputType.numberWithOptions(decimal: true)),
        const SizedBox(height: 16),
        _line('كشف عملاء صان (${_fills.length} عملية)',
            RiyalAmount(_sanTotal.toStringAsFixed(2))),
        _line(
            'النقد المطلوب تسليمه',
            RiyalAmount(_cashDue.toStringAsFixed(2),
                size: 16, weight: FontWeight.w500)),
        const SizedBox(height: 8),
        SanField(
            label: 'النقد المسلَّم فعلياً',
            controller: _cash,
            suffix: 'ر.س',
            width: 508,
            keyboardType: const TextInputType.numberWithOptions(decimal: true)),
        const SizedBox(height: 16),
        if (_cash.text.isNotEmpty && _meters.text.isNotEmpty)
          Container(
            width: 508,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
                color:
                    diff.abs() < 0.01 ? SanColors.blue50 : SanColors.dangerBg,
                borderRadius: BorderRadius.circular(10)),
            child: Text(
              diff.abs() < 0.01
                  ? 'لا يوجد فرق · سيُرسل الكشف لصاحب المحطة للاعتماد'
                  : 'فرق نقدي ${diff.toStringAsFixed(2)} · سيظهر لصاحب المحطة',
              style: TextStyle(
                  fontSize: 14,
                  color:
                      diff.abs() < 0.01 ? SanColors.sea600 : SanColors.danger),
            ),
          ),
        const SizedBox(height: 16),
        SanField(label: 'ملاحظات (اختياري)', controller: _notes, width: 508),
        const SizedBox(height: 24),
        PillButton('إغلاق الوردية وإرسال الكشف',
            color: SanColors.secondary,
            height: 44,
            loading: _closing,
            onPressed: _close),
      ]),
    );

    return LayoutBuilder(builder: (context, c) {
      final wide = c.maxWidth >= 1100;
      return SingleChildScrollView(
        padding: EdgeInsets.all(wide ? 32 : 16),
        child: wide
            ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(flex: 930, child: statement),
                const SizedBox(width: 28),
                Expanded(flex: 572, child: recon)
              ])
            : Column(children: [recon, const SizedBox(height: 24), statement]),
      );
    });
  }

  Widget _line(String l, Widget v) => SizedBox(
        width: 508,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [
            Expanded(
                child: Text(l,
                    style: const TextStyle(
                        fontSize: 14, color: SanColors.black300))),
            v
          ]),
        ),
      );
}
