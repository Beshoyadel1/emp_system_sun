// Attendant (employees portal) – fill flow state: shift → scan/verify → confirm.
import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'core/petrol_api.dart';

class AttendantFillState {
  const AttendantFillState({
    this.loading = false,
    this.shift,
    this.fills = const [],
    this.customer,
    this.tokenOrCode,
    this.error,
    this.lastResult,
    this.submitting = false,
  });
  final bool loading;
  final Map<String, dynamic>? shift; // null = no open shift
  final List<dynamic> fills; // fills of the current shift
  final Map<String, dynamic>? customer; // VerifyCustomer result
  final String? tokenOrCode;
  final String? error;
  final Map<String, dynamic>? lastResult; // ConfirmFill result
  final bool submitting;

  bool get hasShift => shift != null;

  AttendantFillState copyWith({
    bool? loading,
    Map<String, dynamic>? shift,
    bool clearShift = false,
    List<dynamic>? fills,
    Map<String, dynamic>? customer,
    bool clearCustomer = false,
    String? tokenOrCode,
    String? error,
    bool clearError = false,
    Map<String, dynamic>? lastResult,
    bool clearResult = false,
    bool? submitting,
  }) =>
      AttendantFillState(
        loading: loading ?? this.loading,
        shift: clearShift ? null : (shift ?? this.shift),
        fills: fills ?? this.fills,
        customer: clearCustomer ? null : (customer ?? this.customer),
        tokenOrCode: clearCustomer ? null : (tokenOrCode ?? this.tokenOrCode),
        error: clearError ? null : (error ?? this.error),
        lastResult: clearResult ? null : (lastResult ?? this.lastResult),
        submitting: submitting ?? this.submitting,
      );
}

class AttendantFillCubit extends Cubit<AttendantFillState> {
  AttendantFillCubit({required this.api, required this.employeeId})
      : super(const AttendantFillState());
  Timer? _expiry;
  DateTime? get _deadline =>
      toDate(pick(state.customer ?? {}, 'VERIFIEDUNTIL'));
  void _expired() {
    if (!state.submitting)
      emit(state.copyWith(
          clearCustomer: true,
          error: 'انتهت مهلة التحقق. امسح الكود من جديد.'));
  }

  @override
  Future<void> close() {
    _expiry?.cancel();
    return super.close();
  }

  final PetrolApi api;
  final int employeeId;

  @override
  void emit(AttendantFillState next) {
    if (!isClosed) super.emit(next);
  }

  Future<void> load() async {
    emit(state.copyWith(loading: true, clearError: true));
    try {
      final r = await api.getCurrentShift(employeeId);
      final shift = r['shift'] ?? r['Shift'];
      emit(state.copyWith(
        loading: false,
        shift: shift == null ? null : Map<String, dynamic>.from(shift),
        clearShift: shift == null,
        fills: List<dynamic>.from(r['fills'] ?? r['Fills'] ?? const []),
      ));
    } catch (e) {
      emit(state.copyWith(loading: false, error: e.toString()));
    }
  }

  Future<void> openShift({String? pumps}) async {
    emit(state.copyWith(loading: true, clearError: true));
    try {
      await api.openShift(employeeId: employeeId, pumps: pumps);
      await load();
    } catch (e) {
      emit(state.copyWith(loading: false, error: e.toString()));
    }
  }

  /// Called with the scanned QR value or the 6-digit code typed by the attendant.
  Future<void> verify(String tokenOrCode) async {
    final v = tokenOrCode.trim();
    if (v.isEmpty ||
        state.loading ||
        state.submitting ||
        state.customer != null) return;
    emit(state.copyWith(loading: true, clearError: true, clearResult: true));
    try {
      final c =
          await api.verifyCustomer(employeeId: employeeId, tokenOrCode: v);
      if (isClosed) return;
      emit(state.copyWith(loading: false, customer: c, tokenOrCode: v));
      _expiry?.cancel();
      final until = _deadline;
      if (until != null)
        _expiry = Timer(until.difference(DateTime.now()), _expired);
    } catch (e) {
      emit(state.copyWith(
          loading: false, error: e.toString(), clearCustomer: true));
    }
  }

  Future<bool> confirm(
      {required int provServiceId,
      double? amount,
      double? liters,
      String? pumpNo,
      String? meterImageBase64}) async {
    if (state.loading || state.submitting || state.tokenOrCode == null)
      return false;
    final until = _deadline;
    if (until != null && !until.isAfter(DateTime.now())) {
      _expired();
      return false;
    }
    emit(state.copyWith(submitting: true, clearError: true));
    try {
      final r = await api.confirmFill(
        employeeId: employeeId,
        tokenOrCode: state.tokenOrCode!,
        provServiceId: provServiceId,
        amount: amount,
        liters: liters,
        pumpNo: pumpNo,
        meterImageBase64: meterImageBase64,
      );
      _expiry?.cancel();
      emit(state.copyWith(
          submitting: false, lastResult: r, clearCustomer: true));
      await load();
      return true;
    } catch (e) {
      emit(state.copyWith(submitting: false, error: e.toString()));
      if (until != null && !until.isAfter(DateTime.now())) _expired();
      return false;
    }
  }

  void cancelCustomer() {
    if (state.submitting) return;
    _expiry?.cancel();
    emit(state.copyWith(clearCustomer: true, clearError: true));
  }
}
