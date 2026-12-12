import 'package:emp_system_sun/core/api/dio_function/api_constants.dart';

class ProviderWorkingServices {
  ProviderWorkingServices.fromJson(Map<String, dynamic> json) {
    final fields = json.map((key, value) => MapEntry(key.toLowerCase(), value));
    bool isEnabled(String field) => fields[field] == true;

    _enabledCategoryIds = {
      if (isEnabled('maintenanceandinternalservices'))
        MainCategoryConstants.maintenanceAndInternalServicesID,
      if (isEnabled('mobileservices'))
        MainCategoryConstants.mobileServicesAndTransportationID,
      if (isEnabled('spareparts')) MainCategoryConstants.carSparePartsID,
      if (isEnabled('servicepackage')) MainCategoryConstants.servicePackagesID,
      if (isEnabled('petrol')) MainCategoryConstants.petrolMainID,
    };
    harage = isEnabled('harage');
  }

  static final _categories = MainCategoryConstants();
  static final _categoryByService = <int, int>{
    MainCategoryConstants.maintenanceAndInternalServicesID:
        MainCategoryConstants.maintenanceAndInternalServicesID,
    for (final id in _categories.maintenanceSubCategories)
      id: MainCategoryConstants.maintenanceAndInternalServicesID,
    MainCategoryConstants.mobileServicesAndTransportationID:
        MainCategoryConstants.mobileServicesAndTransportationID,
    for (final id in _categories.mobileSubCategories)
      id: MainCategoryConstants.mobileServicesAndTransportationID,
    MainCategoryConstants.carSparePartsID:
        MainCategoryConstants.carSparePartsID,
    for (final id in _categories.sparePartsSubCategories)
      id: MainCategoryConstants.carSparePartsID,
    MainCategoryConstants.servicePackagesID:
        MainCategoryConstants.servicePackagesID,
    MainCategoryConstants.petrolMainID: MainCategoryConstants.petrolMainID,
    for (final id in _categories.petrolSubCategories)
      id: MainCategoryConstants.petrolMainID,
  };

  late final Set<int> _enabledCategoryIds;
  late final bool harage;

  bool supportsService(int serviceId, {int? parentId}) =>
      _enabledCategoryIds.contains(
        _categoryByService[serviceId] ?? _categoryByService[parentId],
      );
}
