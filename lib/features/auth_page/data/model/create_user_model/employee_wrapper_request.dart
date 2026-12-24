import 'package:emp_system_sun/features/auth_page/data/model/create_user_model/employee_details_request.dart';

class EmployeeWrapperRequest {
  final EmployeeDetailsRequest? employeeDetails;
  final List<int> serviceIds;
  final EmployeePermissionsRequest? permissions;

  const EmployeeWrapperRequest({
    this.employeeDetails,
    this.serviceIds = const [],
    this.permissions,
  });

  factory EmployeeWrapperRequest.fromJson(
    dynamic json,
  ) {
    if (json == null || json is! Map) {
      return const EmployeeWrapperRequest();
    }

    dynamic field(String name) {
      for (final entry in json.entries) {
        if (entry.key.toString().toLowerCase() == name.toLowerCase()) {
          return entry.value;
        }
      }
      return null;
    }

    final employeeJson = field('employeeDetails');
    final servicesJson = field('serviceIds') ?? field('services');
    final permissionsJson = field('permissions');

    return EmployeeWrapperRequest(
      employeeDetails: employeeJson is Map
          ? EmployeeDetailsRequest.fromJson(
              Map<String, dynamic>.from(
                employeeJson,
              ),
            )
          : null,
      serviceIds: servicesJson is List
          ? servicesJson
              .map((id) => int.tryParse('$id'))
              .whereType<int>()
              .toList()
          : const [],
      permissions: permissionsJson is Map
          ? EmployeePermissionsRequest.fromJson(
              Map<String, dynamic>.from(
                permissionsJson,
              ),
            )
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      "employeeDetails": employeeDetails?.toJson(),
      "serviceIds": serviceIds,
      "permissions": permissions?.toJson(),
    };
  }
}

class EmployeePermissionsRequest {
  final int? employeeId;

  final bool? acceptAllOrders;
  final bool? acceptAndRefuseAndAssignOrders;
  final bool? harage;
  final bool? maintenanceAndInternalServices;
  final bool? mobileServices;
  final bool? spareParts;
  final bool? servicePackage;
  final bool? petrol;
  final bool? cancelPetrolFill;

  const EmployeePermissionsRequest({
    this.employeeId,
    this.acceptAllOrders,
    this.acceptAndRefuseAndAssignOrders,
    this.harage,
    this.maintenanceAndInternalServices,
    this.mobileServices,
    this.spareParts,
    this.servicePackage,
    this.petrol,
    this.cancelPetrolFill,
  });

  factory EmployeePermissionsRequest.fromJson(
    Map<String, dynamic> json,
  ) {
    dynamic permission(String name) {
      for (final entry in json.entries) {
        if (entry.key.toLowerCase() == name.toLowerCase()) return entry.value;
      }
      return null;
    }

    bool? flag(String name) =>
        switch (permission(name)?.toString().toLowerCase()) {
          'true' || '1' => true,
          'false' || '0' => false,
          _ => null,
        };

    return EmployeePermissionsRequest(
      employeeId: int.tryParse('${permission('employeeid')}'),
      acceptAllOrders: flag('acceptallorders'),
      acceptAndRefuseAndAssignOrders: flag('acceptandrefuseandassignorders'),
      harage: flag('harage'),
      maintenanceAndInternalServices: flag('maintenanceandinternalservices'),
      mobileServices: flag('mobileservices'),
      spareParts: flag('spareparts'),
      servicePackage: flag('servicepackage'),
      petrol: flag('petrol'),
      cancelPetrolFill: flag('cancelpetrolfill'),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      "employeeid": employeeId,
      "acceptallorders": acceptAllOrders,
      "acceptandrefuseandassignorders": acceptAndRefuseAndAssignOrders,
      "harage": harage,
      "maintenanceandinternalservices": maintenanceAndInternalServices,
      "mobileservices": mobileServices,
      "spareparts": spareParts,
      "servicepackage": servicePackage,
      "petrol": petrol,
      "cancelpetrolfill": cancelPetrolFill,
    };
  }
}
