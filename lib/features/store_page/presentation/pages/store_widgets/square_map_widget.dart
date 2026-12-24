import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../../../core/language/language.dart';
import '../../../../../core/language/language_constant.dart';
import '../../../../../core/theming/colors.dart';
import '../../bloc/location_cubit/location_cubit.dart';
import '../../bloc/location_cubit/location_state.dart';
import 'flutter_map_widget.dart';

class SquareMapWidget extends StatefulWidget {
  const SquareMapWidget({super.key});

  @override
  State<SquareMapWidget> createState() => _SquareMapWidgetState();
}

class _SquareMapWidgetState extends State<SquareMapWidget> {
  final _mapController = MapController();
  final _searchController = TextEditingController();
  late final LatLng _initialCenter;

  @override
  void initState() {
    super.initState();
    _initialCenter = context.read<LocationCubit>().state.selectedLocation ??
        LocationCubit.defaultCenter;
  }

  @override
  void dispose() {
    _searchController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  void _changeZoom(double step) {
    final zoom = (_mapController.zoom + step)
        .clamp(FlutterMapWidget.minZoom, FlutterMapWidget.maxZoom)
        .toDouble();
    _mapController.move(_mapController.center, zoom);
  }

  void _submitSearch() {
    final cubit = context.read<LocationCubit>();
    if (cubit.state.pending == LocationRequest.search) return;
    cubit.searchLocation(_searchController.text);
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<LocationCubit>();
    final translate = AppLocalizations.of(context).translate;

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 456),
      child: BlocConsumer<LocationCubit, LocationState>(
        listenWhen: (_, state) => state.recenter,
        listener: (_, state) {
          _mapController.move(state.selectedLocation!, _mapController.zoom);
        },
        builder: (context, state) {
          final searching = state.pending == LocationRequest.search;
          final locating = state.pending == LocationRequest.device;
          final errorKey = state.errorKey;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              TextField(
                controller: _searchController,
                textInputAction: TextInputAction.search,
                onChanged: (_) => cubit.searchTextChanged(),
                onSubmitted: (_) => _submitSearch(),
                decoration: InputDecoration(
                  hintText: translate(AppLanguageKeys.branchMapSearch),
                  border: const OutlineInputBorder(),
                  isDense: true,
                  suffixIcon: IconButton(
                    tooltip: translate(AppLanguageKeys.branchMapSearch),
                    onPressed: searching ? null : _submitSearch,
                    icon: searching
                        ? const _MapProgress()
                        : const Icon(Icons.search),
                  ),
                ),
              ),
              if (errorKey != null)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    translate(errorKey),
                    style:
                        TextStyle(color: Theme.of(context).colorScheme.error),
                  ),
                ),
              SizedBox(
                height: 370,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      FlutterMapWidget(
                        initialCenter: _initialCenter,
                        selectedLocation: state.selectedLocation,
                        mapController: _mapController,
                        onLocationSelected: cubit.selectLocation,
                      ),
                      const PositionedDirectional(
                        top: 8,
                        start: 8,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.all(Radius.circular(4)),
                          ),
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                                horizontal: 5, vertical: 3),
                            child: Text(
                              '© OpenStreetMap contributors',
                              textDirection: TextDirection.ltr,
                              style: TextStyle(
                                  fontSize: 10, color: Colors.black87),
                            ),
                          ),
                        ),
                      ),
                      PositionedDirectional(
                        bottom: 12,
                        end: 12,
                        child: Column(
                          spacing: 8,
                          children: [
                            IconButton.filled(
                              style: _buttonStyle,
                              tooltip:
                                  translate(AppLanguageKeys.branchMapZoomIn),
                              onPressed: () => _changeZoom(1),
                              icon: const Icon(Icons.add),
                            ),
                            IconButton.filled(
                              style: _buttonStyle,
                              tooltip:
                                  translate(AppLanguageKeys.branchMapZoomOut),
                              onPressed: () => _changeZoom(-1),
                              icon: const Icon(Icons.remove),
                            ),
                            IconButton.filled(
                              style: _buttonStyle,
                              tooltip: translate(
                                  AppLanguageKeys.branchMapCurrentLocation),
                              onPressed:
                                  locating ? null : cubit.getUserLocation,
                              icon: locating
                                  ? const _MapProgress()
                                  : const Icon(Icons.my_location),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  static final _buttonStyle = IconButton.styleFrom(
    backgroundColor: Colors.white,
    foregroundColor: AppColors.orangeColor,
    disabledBackgroundColor: Colors.white,
  );
}

class _MapProgress extends StatelessWidget {
  const _MapProgress();

  @override
  Widget build(BuildContext context) {
    return const SizedBox.square(
      dimension: 18,
      child: CircularProgressIndicator(strokeWidth: 2),
    );
  }
}
