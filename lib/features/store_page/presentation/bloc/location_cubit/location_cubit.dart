import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../../../../../core/language/language_constant.dart';
import 'location_state.dart';

class LocationCubit extends Cubit<LocationState> {
  LocationCubit({LatLng? initialLocation})
      : super(LocationState(selectedLocation: initialLocation));

  static final defaultCenter = LatLng(24.7136, 46.6753);
  static const _requestTimeout = Duration(seconds: 15);

  int _requestVersion = 0;

  bool _isCurrent(int version) => !isClosed && version == _requestVersion;

  void selectLocation(LatLng location) {
    _requestVersion++;
    emit(LocationState(selectedLocation: location));
  }

  void searchTextChanged() {
    if (state.pending == LocationRequest.device) return;
    if (state.pending == null && state.errorKey == null) return;

    _requestVersion++;
    emit(LocationState(selectedLocation: state.selectedLocation));
  }

  Future<void> getUserLocation() async {
    final version = ++_requestVersion;
    emit(LocationState(
      selectedLocation: state.selectedLocation,
      pending: LocationRequest.device,
    ));

    try {
      if (!kIsWeb) {
        var permission = await Geolocator.checkPermission();
        if (!_isCurrent(version)) return;
        if (permission == LocationPermission.denied) {
          permission = await Geolocator.requestPermission();
        }
        if (!_isCurrent(version)) return;
        if (permission == LocationPermission.denied ||
            permission == LocationPermission.deniedForever) {
          _showError(version, AppLanguageKeys.branchMapDeviceError);
          return;
        }
      }

      // On the web this call itself triggers the browser permission prompt.
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: _requestTimeout,
        ),
      );
      if (_isCurrent(version)) {
        emit(LocationState(
          selectedLocation: LatLng(position.latitude, position.longitude),
          recenter: true,
        ));
      }
    } catch (_) {
      _showError(version, AppLanguageKeys.branchMapDeviceError);
    }
  }

  Future<void> searchLocation(String query) async {
    final text = query.trim();
    if (text.isEmpty) return;

    final version = ++_requestVersion;
    emit(LocationState(
      selectedLocation: state.selectedLocation,
      pending: LocationRequest.search,
    ));

    try {
      final url = Uri.https('nominatim.openstreetmap.org', '/search', {
        'q': text,
        'format': 'json',
        'limit': '1',
      });
      final response = await http.get(url, headers: {
        if (!kIsWeb) 'User-Agent': 'com.example.emp_system_sun',
      }).timeout(_requestTimeout);

      if (!_isCurrent(version)) return;
      if (response.statusCode != 200) {
        _showError(version, AppLanguageKeys.branchMapSearchError);
        return;
      }

      final results = jsonDecode(response.body) as List<dynamic>;
      if (results.isEmpty) {
        _showError(version, AppLanguageKeys.branchMapNoResults);
        return;
      }

      final result = results.first as Map<String, dynamic>;
      final location = LatLng(
        double.parse(result['lat'] as String),
        double.parse(result['lon'] as String),
      );
      emit(LocationState(selectedLocation: location, recenter: true));
    } catch (_) {
      _showError(version, AppLanguageKeys.branchMapSearchError);
    }
  }

  void _showError(int version, String key) {
    if (_isCurrent(version)) {
      emit(LocationState(
          selectedLocation: state.selectedLocation, errorKey: key));
    }
  }
}
