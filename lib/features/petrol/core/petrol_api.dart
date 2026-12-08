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

  Future<Map<String, dynamic>> confirmFill({
    required int employeeId,
    required String tokenOrCode,
    required int provServiceId,
    double? amount,
    double? liters,
    String? pumpNo,
    String? meterImageBase64,
  }) async =>
      Map<String, dynamic>.from(await _post('/Petrol/ConfirmFill', body: {
        'EMPLOYEEID': employeeId,
        'TOKENORCODE': tokenOrCode,
        'PROVSERVICEID': provServiceId,
        'AMOUNT': amount,
        'LITERS': liters,
        'PUMPNO': pumpNo,
        'METERIMAGEBASE64': meterImageBase64,
      }));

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
