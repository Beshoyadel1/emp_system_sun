import 'package:emp_system_sun/core/api/dio_function/api_constants.dart';
import 'package:emp_system_sun/core/services/auth_session.dart';
import 'package:emp_system_sun/core/theming/auth_local_storage.dart';
import 'package:emp_system_sun/features/auth_page/data/datasource/get_user_info_datasource/get_user_info_datasource.dart';
import 'package:emp_system_sun/features/auth_page/data/request/get_user_inf_request/get_user_info_datasource.dart';
import 'package:emp_system_sun/features/service_emp_view/data/datasource/get_services_datasource/get_employee_services_repository.dart';
import 'package:emp_system_sun/features/service_emp_view/data/datasource/get_services_datasource/get_provider_working_services_repository.dart';
import 'package:emp_system_sun/features/service_emp_view/data/model/get_employee_services_model/employee_service_model.dart';
import 'package:emp_system_sun/features/service_emp_view/data/model/provider_working_services.dart';
import 'package:emp_system_sun/features/service_emp_view/data/request/get_employee_services_request/get_employee_services_request.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'employee_services_state.dart';

class EmployeeServicesCubit extends Cubit<EmployeeServicesState> {
  EmployeeServicesCubit() : super(EmployeeServicesInitial());
  List<EmployeeServiceModel> services = [];
  ProviderWorkingServices? providerWorkingServices;
  int _request = 0;

  void reset() {
    _request++;
    services = [];
    providerWorkingServices = null;
    if (!isClosed) emit(EmployeeServicesInitial());
  }

  Future<void> getEmployeeServices({bool refreshPermissions = false}) async {
    if (isClosed) return;
    final version = AuthSession.version;
    final request = ++_request;
    bool current() =>
        !isClosed && request == _request && AuthSession.isCurrent(version);
    ProviderWorkingServices? workingServices;
    emit(EmployeeServicesLoading());
    try {
      final user = await AuthLocalStorage.getUser();
      if (!current()) return;
      final employeeId = user?.userid;
      if (employeeId == null) {
        services = [];
        providerWorkingServices = null;
        emit(EmployeeServicesError('Employee Id Not Found'));
        return;
      }
      var employee = user?.employeeDetails;
      if (refreshPermissions) {
        final profile = await getUserInfoFunction(
          request: GetUserInfoRequest(
            userId: employeeId,
            userType: UserType.employeeUser,
          ),
        );
        if (!current()) return;
        if (profile.userid != employeeId) {
          throw StateError('Employee profile ID does not match the session');
        }
        employee = profile.employeeDetails;
        final saved = await AuthLocalStorage.updateEmployeeAccess(
          version: version,
          userId: employeeId,
          employee: employee,
        );
        if (!saved || !current()) return;
      }
      final workingServicesRequest = getProviderWorkingServices(
        employee?.employeeDetails?.provid,
      );
      final List<EmployeeServiceModel> result;
      try {
        result = await getEmployeeServicesFunction(
          request: GetEmployeeServicesRequest(employeeId: employeeId),
        );
      } finally {
        workingServices = await workingServicesRequest;
      }
      if (!current()) return;
      services = result;
      providerWorkingServices = workingServices;
      emit(EmployeeServicesSuccess(services));
    } catch (e) {
      if (!current()) return;
      services = [];
      providerWorkingServices = workingServices;
      emit(EmployeeServicesError(e.toString()));
    }
  }
}
