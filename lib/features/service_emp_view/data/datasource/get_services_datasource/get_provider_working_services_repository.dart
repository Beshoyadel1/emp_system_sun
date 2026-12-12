import 'package:dio/dio.dart';
import 'package:emp_system_sun/core/api/dio_function/api_constants.dart';
import 'package:emp_system_sun/core/api/dio_function/dio_controller.dart';
import 'package:emp_system_sun/features/service_emp_view/data/model/provider_working_services.dart';

Future<ProviderWorkingServices?> getProviderWorkingServices(
  int? providerId,
) async {
  if (providerId == null || providerId <= 0) return null;

  try {
    final response = await Network.getData(
      '${ApiLink.getProviderWorkingServices}?providerId=$providerId',
    );
    final body = response.data;
    if (body is Map && body['success'] == true) {
      final data = body['data'];
      if (data is Map<String, dynamic>) {
        return ProviderWorkingServices.fromJson(data);
      }
    }
  } on DioException {
    // Category pages can still use the permissions returned at login.
  }
  return null;
}
