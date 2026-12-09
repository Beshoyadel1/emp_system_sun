import 'package:flutter/material.dart';

import '../../core/theming/colors.dart';
import 'core/petrol_api.dart';

class AttendantHistoryPage extends StatefulWidget {
  const AttendantHistoryPage(
      {super.key, required this.employeeId, required this.canCancel});
  final int employeeId;
  final bool canCancel;
  @override
  State<AttendantHistoryPage> createState() => _AttendantHistoryPageState();
}

class _AttendantHistoryPageState extends State<AttendantHistoryPage> {
  final api = PetrolApi();
  bool shifts = false;
  int page = 1;
  late Future<List<Map>> rows = load();
  Future<List<Map>> load() =>
      api.history(widget.employeeId, page, shifts: shifts);
  void refresh() => setState(() => rows = load());
  @override
  Widget build(BuildContext context) => Column(children: [
        Wrap(spacing: 12, children: [
          for (final tab in [false, true])
            ChoiceChip(
                label: Text(tab ? 'الورديات' : 'التعبئات'),
                selected: shifts == tab,
                selectedColor: AppColors.orangeColor,
                backgroundColor: AppColors.whiteColor,
                side: BorderSide(
                  color: shifts == tab
                      ? AppColors.orangeColor
                      : AppColors.cardStroke,
                ),
                labelStyle: const TextStyle(color: AppColors.darkColor),
                checkmarkColor: AppColors.darkColor,
                onSelected: (_) {
                  if (shifts == tab) return;
                  shifts = tab;
                  page = 1;
                  refresh();
                })
        ]),
        Expanded(
            child: FutureBuilder<List<Map>>(
                future: rows,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done)
                    return const Center(child: CircularProgressIndicator());
                  if (snapshot.hasError)
                    return Center(
                        child: TextButton(
                            onPressed: refresh,
                            child: Text('تعذر تحميل السجل · إعادة المحاولة')));
                  final entries = snapshot.requireData;
                  return Column(children: [
                    Expanded(
                        child: entries.isEmpty
                            ? const Center(child: Text('لا توجد عمليات'))
                            : ListView.builder(
                                itemCount: entries.length,
                                itemBuilder: (context, i) {
                                  final row = entries[i];
                                  if (shifts) {
                                    final status = toI(pick(row, 'STATUS'));
                                    const labels = [
                                      'مفتوحة',
                                      'بانتظار الاعتماد',
                                      'معتمدة',
                                      'مرفوضة'
                                    ];
                                    return ListTile(
                                        title: Text(
                                            'وردية ${pick(row, 'ID')} · ${shortDate(pick(row, 'STARTDATE'))}'),
                                        subtitle: Text(
                                            '${pick(row, 'FILLSCOUNT') ?? 0} عملية · ${money(pick(row, 'SANTOTAL'))} ر.س'),
                                        trailing: Text(status >= 0 &&
                                                status < labels.length
                                            ? labels[status]
                                            : '—'));
                                  }
                                  return ListTile(
                                      title: Text(
                                          '${money(pick(row, 'AMOUNT'))} ر.س · ${pick(row, 'LITERS') ?? '—'} لتر'),
                                      subtitle:
                                          Text(shortDate(pick(row, 'DATE'))),
                                      trailing: FillAction(
                                          key: ValueKey(pick(row, 'ID') ??
                                              pick(row, 'FILLID')),
                                          row: row,
                                          employeeId: widget.employeeId,
                                          canCancel: widget.canCancel,
                                          shiftStatus: pick(row, 'SHIFTSTATUS'),
                                          api: api,
                                          onChanged: refresh));
                                })),
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      TextButton(
                          onPressed: page <= 1
                              ? null
                              : () {
                                  page--;
                                  refresh();
                                },
                          child: const Text('السابق')),
                      Text('$page'),
                      TextButton(
                          onPressed: entries.length < 20
                              ? null
                              : () {
                                  page++;
                                  refresh();
                                },
                          child: const Text('التالي'))
                    ])
                  ]);
                }))
      ]);
}

class FillAction extends StatefulWidget {
  const FillAction(
      {super.key,
      required this.row,
      required this.employeeId,
      required this.canCancel,
      required this.shiftStatus,
      required this.api,
      required this.onChanged});
  final Map row;
  final int employeeId;
  final bool canCancel;
  final dynamic shiftStatus;
  final PetrolApi api;
  final VoidCallback onChanged;
  @override
  State<FillAction> createState() => _FillActionState();
}

class _FillActionState extends State<FillAction> {
  bool busy = false;
  bool get eligible {
    final status = widget.shiftStatus;
    final date = toDate(pick(widget.row, 'DATE'));
    return widget.canCancel &&
        !cancelledFill(widget.row) &&
        (status == null || [0, 3].contains(toI(status))) &&
        date != null &&
        DateTime.now().isBefore(date.add(const Duration(minutes: 5))) &&
        toI(pick(widget.row, 'FILLID') ?? pick(widget.row, 'ID')) > 0;
  }

  Future<void> cancel() async {
    if (busy || !eligible) return;
    setState(() => busy = true);
    var reason = '';
    try {
      final answer = await showDialog<String>(
          context: context,
          builder: (ctx) => StatefulBuilder(
              builder: (ctx, update) => AlertDialog(
                      title: const Text('إلغاء التعبئة'),
                      content: TextField(
                          autofocus: true,
                          decoration:
                              const InputDecoration(labelText: 'سبب الإلغاء'),
                          onChanged: (v) => update(() => reason = v.trim())),
                      actions: [
                        TextButton(
                            onPressed: () => Navigator.pop(ctx),
                            child: const Text('رجوع')),
                        TextButton(
                            onPressed: reason.isEmpty
                                ? null
                                : () => Navigator.pop(ctx, reason),
                            child: const Text('تأكيد الإلغاء'))
                      ])));
      if (!mounted || answer == null) return;
      if (!eligible) throw PetrolApiException('انتهت مهلة إلغاء التعبئة');
      await widget.api.cancelFill(widget.employeeId,
          toI(pick(widget.row, 'FILLID') ?? pick(widget.row, 'ID')), answer);
      if (mounted) widget.onChanged();
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => eligible
      ? TextButton(
          onPressed: busy ? null : cancel, child: const Text('إلغاء التعبئة'))
      : Text(cancelledFill(widget.row) ? 'ملغاة' : 'ناجحة');
}
