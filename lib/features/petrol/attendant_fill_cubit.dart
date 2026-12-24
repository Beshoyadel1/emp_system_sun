import 'dart:async';
import 'dart:convert';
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
    this.awaitingCustomer = false,
    this.statusUnavailable = false,
    this.confirmationCancelled = false,
  });
  final bool loading;
  final Map<String, dynamic>? shift; // null = no open shift
  final List<dynamic> fills; // fills of the current shift
  final Map<String, dynamic>? customer; // VerifyCustomer result
  final String? tokenOrCode;
  final String? error;
  final Map<String, dynamic>? lastResult;
  final bool submitting;
  final bool awaitingCustomer;
  final bool statusUnavailable;
  final bool confirmationCancelled;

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
    bool? awaitingCustomer,
    bool? statusUnavailable,
    bool? confirmationCancelled,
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
        awaitingCustomer: awaitingCustomer ?? this.awaitingCustomer,
        statusUnavailable: statusUnavailable ?? this.statusUnavailable,
        confirmationCancelled:
            confirmationCancelled ?? this.confirmationCancelled,
      );
}

class AttendantFillCubit extends Cubit<AttendantFillState> {
  AttendantFillCubit({required this.api, required this.employeeId})
      : super(const AttendantFillState());
  Timer? _expiry;
  Timer? _statusCheck;
  int _pollGeneration = 0;
  int _shiftRequest = 0;
  DateTime? get _deadline =>
      toDate(pick(state.customer ?? {}, 'VERIFIEDUNTIL'));
  void _expired() {
    if (!state.submitting && !state.awaitingCustomer) {
      emit(state.copyWith(
          clearCustomer: true,
          error: 'انتهت مهلة التحقق. امسح الكود من جديد.'));
    }
  }

  @override
  Future<void> close() {
    _expiry?.cancel();
    _statusCheck?.cancel();
    return super.close();
  }

  final PetrolApi api;
  final int employeeId;

  @override
  void emit(AttendantFillState state) {
    if (!isClosed) super.emit(state);
  }

  Future<void> load() async {
    if (state.submitting) return;
    final request = ++_shiftRequest;
    emit(state.copyWith(loading: true, clearError: true));
    try {
      final r = await api.getCurrentShift(employeeId);
      if (isClosed || request != _shiftRequest) return;
      final shift = r['shift'] ?? r['Shift'];
      emit(state.copyWith(
        loading: false,
        shift: shift == null ? null : Map<String, dynamic>.from(shift),
        clearShift: shift == null,
        fills: List<dynamic>.from(r['fills'] ?? r['Fills'] ?? const []),
      ));
    } catch (e) {
      if (isClosed || request != _shiftRequest) return;
      emit(state.copyWith(loading: false, error: e.toString()));
    }
  }

  Future<void> openShift({String? pumps}) async {
    if (state.loading || state.hasShift) return;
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
        !state.hasShift ||
        state.loading ||
        state.submitting ||
        state.customer != null) {
      return;
    }
    emit(state.copyWith(
      loading: true,
      clearError: true,
      clearResult: true,
      confirmationCancelled: false,
    ));
    try {
      final c =
          await api.verifyCustomer(employeeId: employeeId, tokenOrCode: v);
      if (isClosed) return;
      emit(state.copyWith(loading: false, customer: c, tokenOrCode: v));
      _expiry?.cancel();
      final until = _deadline;
      if (until != null) {
        _expiry = Timer(until.difference(DateTime.now()), _expired);
      }
    } catch (e) {
      emit(state.copyWith(
          loading: false, error: e.toString(), clearCustomer: true));
    }
  }

  Future<void> confirm({
    required String pumpNo,
    String? meterImageBase64,
  }) async {
    final customer = state.customer;
    final tokenOrCode = state.tokenOrCode;
    if (state.loading ||
        state.submitting ||
        state.awaitingCustomer ||
        !state.hasShift ||
        customer == null ||
        tokenOrCode == null ||
        pick(customer, 'CANFILL') != true ||
        !PetrolRequestedFuel.fromJson(customer).isComplete ||
        pumpNo.trim().isEmpty) {
      return;
    }
    final until = _deadline;
    if (until != null && !until.isAfter(DateTime.now())) {
      _expired();
      return;
    }
    emit(state.copyWith(submitting: true, clearError: true));
    try {
      final response = await api.requestFillConfirmation(
        employeeId: employeeId,
        tokenOrCode: tokenOrCode,
        pumpNo: pumpNo,
        meterImageBase64: meterImageBase64,
      );
      if (isClosed) return;
      _expiry?.cancel();
      final token = _readToken(pick(response, 'TOKEN')?.toString()) ??
          _readToken(pick(customer, 'TOKEN')?.toString()) ??
          _readToken(tokenOrCode);
      emit(state.copyWith(
        submitting: false,
        awaitingCustomer: true,
        statusUnavailable: token == null,
      ));
      if (token != null) _scheduleStatusCheck(token, ++_pollGeneration);
    } catch (e) {
      emit(state.copyWith(submitting: false, error: e.toString()));
      if (until != null && !until.isAfter(DateTime.now())) _expired();
    }
  }

  void _scheduleStatusCheck(String token, int generation) {
    _statusCheck = Timer(
      const Duration(seconds: 2),
      () => _checkStatus(token, generation),
    );
  }

  Future<void> _checkStatus(String token, int generation) async {
    try {
      final status = await api.getTokenStatus(token);
      if (isClosed || generation != _pollGeneration) return;
      if (status.state == PetrolTokenState.cancelled) {
        emit(state.copyWith(
          awaitingCustomer: false,
          statusUnavailable: false,
          clearCustomer: true,
          confirmationCancelled: true,
        ));
        return;
      }
      if (status.completed) {
        emit(state.copyWith(
          awaitingCustomer: false,
          statusUnavailable: false,
          clearError: true,
          clearCustomer: true,
          lastResult: status.fill ?? const {},
        ));
        await load();
        return;
      }
      emit(state.copyWith(statusUnavailable: false));
    } catch (_) {
      if (isClosed || generation != _pollGeneration) return;
      emit(state.copyWith(statusUnavailable: true));
    }
    _scheduleStatusCheck(token, generation);
  }

  static String? _readToken(String? value) {
    if (value == null) return null;
    if (value.startsWith('SANP-')) return value;
    if (value.startsWith('{')) {
      try {
        final json = jsonDecode(value);
        if (json is Map) return _readToken(pick(json, 'TOKEN')?.toString());
      } on FormatException {
        return null;
      }
    }
    final token = Uri.tryParse(value)?.queryParameters['token'];
    return token?.startsWith('SANP-') == true ? token : null;
  }

  void cancelCustomer() {
    if (state.submitting || state.awaitingCustomer) return;
    _expiry?.cancel();
    emit(state.copyWith(clearCustomer: true, clearError: true));
  }

  void stopTracking() {
    if (!state.awaitingCustomer || !state.statusUnavailable) return;
    _pollGeneration++;
    _statusCheck?.cancel();
    emit(state.copyWith(
      awaitingCustomer: false,
      statusUnavailable: false,
      clearCustomer: true,
    ));
    unawaited(load());
  }
}
