import 'package:latlong2/latlong.dart';

enum LocationRequest { search, device }

class LocationState {
  const LocationState({
    this.selectedLocation,
    this.pending,
    this.errorKey,
    this.recenter = false,
  });

  final LatLng? selectedLocation;
  final LocationRequest? pending;
  final String? errorKey;
  final bool recenter;
}
