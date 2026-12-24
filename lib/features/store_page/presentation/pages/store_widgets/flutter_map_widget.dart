import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../../../core/theming/colors.dart';

class FlutterMapWidget extends StatelessWidget {
  const FlutterMapWidget({
    super.key,
    required this.initialCenter,
    required this.selectedLocation,
    required this.mapController,
    required this.onLocationSelected,
  });

  static const minZoom = 2.0;
  static const maxZoom = 19.0;
  static const initialZoom = 13.0;

  final LatLng initialCenter;
  final LatLng? selectedLocation;
  final MapController mapController;
  final ValueChanged<LatLng> onLocationSelected;

  @override
  Widget build(BuildContext context) {
    final point = selectedLocation;
    return FlutterMap(
      mapController: mapController,
      options: MapOptions(
        center: initialCenter,
        zoom: initialZoom,
        minZoom: minZoom,
        maxZoom: maxZoom,
        interactiveFlags: InteractiveFlag.all & ~InteractiveFlag.rotate,
        onTap: (_, point) => onLocationSelected(point),
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.example.emp_system_sun',
          maxZoom: maxZoom,
        ),
        if (point != null)
          MarkerLayer(
            markers: [
              Marker(
                point: point,
                width: 36,
                height: 36,
                // The tip of the 24-unit location icon is at y = 22.
                anchorPos: AnchorPos.exactly(Anchor(18, 33)),
                builder: (_) => const IgnorePointer(
                  child: Icon(
                    Icons.location_on,
                    color: AppColors.orangeColor,
                    size: 36,
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }
}
