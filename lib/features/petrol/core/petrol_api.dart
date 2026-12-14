import 'package:emp_system_sun/core/api/dio_function/dio_controller.dart';
import 'package:dio/dio.dart';

class PetrolApiException implements Exception {
  final String message;
  PetrolApiException(this.message);
  @override
  String toString() => message;
}

class PetrolApi {
  PetrolApi({Dio? dio, this.lang = 'ar'}) : _dio = dio ?? Network.dio;

  final Dio _dio;
  final String lang;

  // ---------------------------------------------------------------- core
  Future<dynamic> _post(String path,
      {Map<String, dynamic>? query, Object? body}) async {
    try {
      final res = await _dio.post(path,
          queryParameters: {'lang': lang, ...?query}, data: body);
      return _unwrap(res.data);
    } on DioException catch (e) {
      throw PetrolApiException(
          _message(e.response?.data) ?? e.message ?? 'Network error');
    }
  }

  Future<dynamic> _get(String path, {Map<String, dynamic>? query}) async {
    try {
      final res =
          await _dio.get(path, queryParameters: {'lang': lang, ...?query});
      return _unwrap(res.data);
    } on DioException catch (e) {
      throw PetrolApiException(
          _message(e.response?.data) ?? e.message ?? 'Network error');
    }
  }

  // API shape: { success: bool, data: ... } or { success: bool, message: "..." }
  dynamic _unwrap(dynamic body) {
    if (body is Map) {
      final success = body['success'] ?? body['Success'] ?? true;
      if (success == false) throw PetrolApiException(_message(body) ?? 'Error');
      if (body.containsKey('data')) return body['data'];
      if (body.containsKey('Data')) return body['Data'];
    }
    return body;
  }

  String? _message(dynamic body) =>
      body is Map ? (body['message'] ?? body['Message'])?.toString() : null;

  // ---------------------------------------------------------------- attendant (employees portal)
  Future<Map<String, dynamic>> verifyCustomer(
          {required int employeeId, required String tokenOrCode}) async =>
      Map<String, dynamic>.from(await _post('/Petrol/VerifyCustomer',
          body: {'EMPLOYEEID': employeeId, 'TOKENORCODE': tokenOrCode}));

  Future<Map<String, dynamic>> requestFillConfirmation({
    required int employeeId,
    required String tokenOrCode,
    required String pumpNo,
    String? meterImageBase64,
  }) async =>
      Map<String, dynamic>.from(
          await _post('/Petrol/RequestFillConfirmation', body: {
        'EMPLOYEEID': employeeId,
        'TOKENORCODE': tokenOrCode,
        'PUMPNO': pumpNo,
        if (meterImageBase64 != null) 'METERIMAGEBASE64': meterImageBase64,
      }));

  Future<PetrolTokenStatus> getTokenStatus(String token) async {
    final data = await _get('/Petrol/GetTokenStatus', query: {'token': token});
    if (data is! Map) {
      throw PetrolApiException('تعذر قراءة حالة تأكيد التعبئة');
    }
    return PetrolTokenStatus.fromJson(data);
  }

  Future<void> cancelFill(int employeeId, int fillId, String reason) async {
    await _post('/Petrol/CancelFill',
        body: {'EMPLOYEEID': employeeId, 'FILLID': fillId, 'REASON': reason});
  }

  Future<List<Map>> history(int employeeId, int page,
      {required bool shifts}) async {
    final data = await _get(
        shifts
            ? '/PetrolShift/GetEmployeeShifts'
            : '/PetrolShift/GetEmployeeFills',
        query: {'employeeId': employeeId, 'page': page, 'pageSize': 20});
    final rows = data is Map ? pick(data, 'DATA') : data;
    if (rows is! List) throw PetrolApiException('تعذر قراءة سجل الموظف');
    return rows.cast<Map>();
  }

  Future<Map<String, dynamic>> openShift(
          {required int employeeId, String? pumps}) async =>
      Map<String, dynamic>.from(await _post('/PetrolShift/OpenShift',
          body: {'EMPLOYEEID': employeeId, 'PUMPS': pumps}));

  Future<Map<String, dynamic>> getCurrentShift(int employeeId) async {
    final data = await _get('/PetrolShift/GetCurrentShift',
        query: {'employeeId': employeeId});
    if (data == null) return {'shift': null, 'fills': const []};
    if (data is Map && toI(pick(data, 'ID')) > 0) {
      final status = pick(data, 'STATUS');
      return {
        'shift': status == null || status.toString() == '0' ? data : null,
        'fills': pick(data, 'Fills') ?? const [],
      };
    }
    if (data is! Map ||
        !data.keys.any((key) => key.toString().toLowerCase() == 'shift')) {
      throw PetrolApiException('رد السيرفر لا يوضح حالة الوردية');
    }
    return {
      'shift': pick(data, 'Shift'),
      'fills': pick(data, 'Fills') ?? const []
    };
  }

  Future<Map<String, dynamic>> closeShift({
    required int shiftId,
    required int employeeId,
    required double meterTotal,
    required double cardPayments,
    required double cashDelivered,
    String? notes,
  }) async =>
      Map<String, dynamic>.from(await _post('/PetrolShift/CloseShift', body: {
        'SHIFTID': shiftId,
        'EMPLOYEEID': employeeId,
        'METERTOTAL': meterTotal,
        'CARDPAYMENTS': cardPayments,
        'CASHDELIVERED': cashDelivered,
        'NOTES': notes,
      }));
}

enum PetrolTokenState { generated, verified, pending, completed, cancelled }

class PetrolTokenStatus {
  PetrolTokenStatus.fromJson(Map json)
      : state = switch (pick(json, 'STATUS')?.toString()) {
          '0' => PetrolTokenState.generated,
          '1' => PetrolTokenState.verified,
          '2' => PetrolTokenState.pending,
          '3' => PetrolTokenState.completed,
          '4' => PetrolTokenState.cancelled,
          _ => null,
        },
        used = pick(json, 'USED') == true,
        fill = switch (pick(json, 'FILL')) {
          final Map data => Map<String, dynamic>.from(data),
          _ => null,
        };

  final PetrolTokenState? state;
  final bool used;
  final Map<String, dynamic>? fill;

  bool get completed =>
      state == PetrolTokenState.completed || (state == null && used);
}

class PetrolRequestedFuel {
  PetrolRequestedFuel.fromJson(Map json)
      : name = pick(json, 'REQUESTEDFUELNAME')?.toString().trim() ?? '',
        price = toD(pick(json, 'PRICEPERLITER')),
        amount = toD(pick(json, 'REQUESTEDAMOUNT')),
        liters = toD(pick(json, 'REQUESTEDLITERS'));

  final String name;
  final double price;
  final double amount;
  final double liters;

  bool get isComplete =>
      name.isNotEmpty &&
      price.isFinite &&
      price > 0 &&
      amount.isFinite &&
      amount > 0 &&
      liters.isFinite &&
      liters > 0;
}

// ------------------------------------------------------------------ small helpers
double toD(dynamic v) => v == null
    ? 0
    : (v is num ? v.toDouble() : double.tryParse(v.toString()) ?? 0);
int toI(dynamic v) =>
    v == null ? 0 : (v is num ? v.toInt() : int.tryParse(v.toString()) ?? 0);
String money(dynamic v) => toD(v).toStringAsFixed(2);
DateTime? toDate(dynamic v) =>
    v == null ? null : DateTime.tryParse(v.toString())?.toLocal();
String shortDate(dynamic v) {
  final d = toDate(v);
  if (d == null) return '—';
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final m = d.minute.toString().padLeft(2, '0');
  return '${d.day}/${d.month}/${d.year} _ $h:$m ${d.hour < 12 ? 'ص' : 'م'}';
}

/// API returns UPPERCASE keys from models and PascalCase for anonymous objects; read either.
dynamic pick(Map m, String key) =>
    m[key] ??
    m.entries
        .where((e) => e.key.toString().toLowerCase() == key.toLowerCase())
        .firstOrNull
        ?.value;
bool cancelledFill(Map row) =>
    pick(row, 'ISCANCELLED') == true || pick(row, 'ISCANCELLED') == 1;
