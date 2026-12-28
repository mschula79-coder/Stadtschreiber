import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart' as geo;
import 'package:maplibre/maplibre.dart' as maplibre;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';
import 'package:stadtschreiber/layout/app_breakpoints.dart';
import 'package:stadtschreiber/models/poi.dart';
import 'package:stadtschreiber/models/poi_selection_modes.dart';
import 'package:stadtschreiber/provider/address_lookup_queue_provider.dart';
import 'package:stadtschreiber/provider/app_state_provider.dart';
import 'package:stadtschreiber/provider/categories_menu_provider.dart';
import 'package:stadtschreiber/provider/categories_provider.dart';
import 'package:stadtschreiber/provider/locale_provider.dart';
import 'package:stadtschreiber/provider/map_controller_provider.dart';
import 'package:stadtschreiber/provider/poi_counts_by_category_provider.dart';
import 'package:stadtschreiber/provider/poi_drag_provider.dart';
import 'package:stadtschreiber/provider/poi_repository_provider.dart';
import 'package:stadtschreiber/provider/poi_search_center_provider.dart';
import 'package:stadtschreiber/provider/poi_service_provider.dart';
import 'package:stadtschreiber/provider/pois_for_categories_provider.dart';
import 'package:stadtschreiber/provider/search_provider.dart';
import 'package:stadtschreiber/provider/supabase_user_state_provider.dart';
import 'package:stadtschreiber/provider/user_favorites_provider.dart';
import 'package:stadtschreiber/provider/visible_pois_menu_state_provider.dart';
import 'package:stadtschreiber/provider/visible_pois_provider.dart';
import 'package:stadtschreiber/provider/camera_provider.dart';
import 'package:stadtschreiber/provider/selected_poi_provider.dart';
import 'package:stadtschreiber/repositories/districts_repository.dart';
import 'package:stadtschreiber/services/geo_json_service.dart';
import 'package:stadtschreiber/services/debug_service.dart';
import 'package:stadtschreiber/state/app_state.dart';
import 'package:stadtschreiber/state/camera_state.dart';
import 'package:stadtschreiber/utils/language_utils.dart';
import 'package:stadtschreiber/widgets/map_credits.dart';
import 'package:stadtschreiber/widgets/modal_confirm_box.dart';
import 'package:stadtschreiber/widgets/poi_list_panel.dart';
import 'package:stadtschreiber/widgets/poi_thumbnails_layer.dart';
import 'package:stadtschreiber/widgets/map_actions.dart';
import 'package:stadtschreiber/widgets/poi_panel.dart';

class MapScreen extends ConsumerStatefulWidget {
  const MapScreen({super.key});

  @override
  ConsumerState<MapScreen> createState() => MapScreenState();
}

class MapScreenState extends ConsumerState<MapScreen> {
  maplibre.MapController? mapController;
  bool _isChangingStyle = false;

  late ProviderSubscription<List<PointOfInterest>> _visiblePoisSub;

  late ProviderSubscription<PointOfInterest?> _selectedPoiSub;

  Offset? userMarkerOffset;
  maplibre.StyleController? mapStyle;
  double? lastKnownUserLat;
  double? lastKnownUserLon;

  final initialLat = 47.55634;
  final initialLon = 7.59253;
  final initialZoom = 13.67;

  bool _systemOverlaysAreVisible = false;

  StreamSubscription<geo.Position>? _positionSubscription;

  @override
  void initState() {
    super.initState();

    _registerSelectedPoiListener();
    _registerVisiblePoisListener();
    _registerCategorySelectionListener();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }

      ref.read(categoriesProvider.notifier).loadCategoryTree();
    });

    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

    SystemChrome.setSystemUIChangeCallback((systemOverlaysAreVisible) async {
      if (!mounted) {
        return;
      }

      if (_systemOverlaysAreVisible == systemOverlaysAreVisible) {
        return;
      }

      setState(() {
        _systemOverlaysAreVisible = systemOverlaysAreVisible;
      });
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _startLocationTracking();
    });
  }

  @override
  void dispose() {
    SystemChrome.setSystemUIChangeCallback(null);

    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

    _selectedPoiSub.close();
    _visiblePoisSub.close();
    _catPoisSub.close();
    _positionSubscription?.cancel();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appState = ref.watch(appStateProvider);
    // ignore: unused_local_variable
    final favorites = ref.watch(userFavoritesProvider);
    final languageCode = ref.watch(localeProvider).languageCode;
    final countryCode = ref.watch(localeProvider).countryCode;

    final poiRepository = ref.read(poiRepositoryProvider);
    final dragPoiState = ref.watch(dragPoiProvider);

    final bool isDraggingPoi = dragPoiState.dragPoi != null;

    final user = ref.watch(supabaseUserStateProvider);

    final isPoiGeomEditMode = appState.isPoiGeomEditMode;
    final isPoiEditMode = appState.isPoiEditMode;

    final selectedPoi = ref.watch(selectedPoiProvider);
    final hasSelectedPoi = selectedPoi != null;
    final bool isDraggingPointMode = ref
        .read(dragPoiProvider.notifier)
        .isDraggingPointMode();

    final bool showPoiList = ref.watch(appStateProvider).isPoiListVisible;

    final bool showPoiPanel =
        hasSelectedPoi && !isPoiGeomEditMode && !isDraggingPoi && !showPoiList;

    ref.watch(poiCountsByCategoryProvider);

    CameraState camera;
    if (isDraggingPoi) {
      camera = ref.read(cameraProvider);
    } else {
      camera = ref.watch(cameraProvider);
    }

    // isPoiGeomEditMode => add points layer
    if (selectedPoi != null) {
      ref.listen<AppStateData>(appStateProvider, (previous, next) {
        debugPrint('AppStateData changed: $previous → $next');

        if (next.isPoiGeomEditMode &&
            (previous == null || !previous.isPoiGeomEditMode)) {
          addPoiPointsLayer(selectedPoi);
        }
        if (!next.isPoiGeomEditMode &&
            previous != null &&
            !previous.isPoiGeomEditMode) {
          removePoiPointsLayer();
        }
      });
    }
    if (userMarkerOffset != null) {
      final screen = mapController?.toScreenLocation(
        maplibre.Geographic(lat: lastKnownUserLat!, lon: lastKnownUserLon!),
      );

      if (screen != null) {
        userMarkerOffset = Offset(screen.dx, screen.dy);
      }
    }

    if (user.loading) {
      return Center(child: CircularProgressIndicator());
    } else {
      return Stack(
        children: [
          // MapLibreMap
          Listener(
            behavior: HitTestBehavior.opaque,
            child: maplibre.MapLibreMap(
              options: maplibre.MapOptions(
                initCenter: maplibre.Geographic(
                  lon: initialLon,
                  lat: initialLat,
                ),
                initZoom: initialZoom,
                gestures: maplibre.MapGestures(
                  rotate: false,
                  pan: true,
                  zoom: true,
                  pitch: false,
                ),
                initStyle:
                    'https://stadtschreiber.duckdns.org/styles/basel-vintage/style.json',
              ),
              onMapCreated: (controller) async {
                mapController = controller;

                final camera = controller.camera;

                ref
                    .read(cameraProvider.notifier)
                    .update(initialLat, initialLon, initialZoom);
                if (camera != null) {
                  ref
                      .read(poiSearchCenterProvider.notifier)
                      .setCenter(
                        lat: camera.center.lat,
                        lon: camera.center.lon,
                      );
                }

                if (lastKnownUserLat != null && lastKnownUserLon != null) {
                  final screen = controller.toScreenLocation(
                    maplibre.Geographic(
                      lat: lastKnownUserLat!,
                      lon: lastKnownUserLon!,
                    ),
                  );

                  if (mounted) {
                    setState(() {
                      userMarkerOffset = Offset(screen.dx, screen.dy);
                    });
                  }
                }
              },

              onEvent: (event) async {
                /*                   DebugService.log('MapEvent: $event.runtimeType'); */
                // check for double events and add break if necessary
                switch (event) {
                  // double click ist bei MapLibreMap deaktiviert!!
                  case maplibre.MapEventDoubleClick():
                    break;
                  case maplibre.MapEventStyleLoaded():
                    ref.read(mapControllerProvider.notifier).state =
                        mapController;
                    mapStyle = event.style;

                    // Wenn ein POI ausgewählt ist → Geometrie-Layer neu aufbauen
                    final selectedPoi = ref.read(selectedPoiProvider);
                    if (selectedPoi != null) {
                      addPoiGeometrieLayer(selectedPoi);
                      updatePoiPointsData(selectedPoi);
                    }
                    break;

                  case maplibre.MapEventLongClick(
                    point: maplibre.Geographic(),
                    screenPoint: Offset(),
                  ):
                    // Long press on map without poi edit mode -> create new poi
                    if (isPoiGeomEditMode) {
                      // start dragging / add new point
                      List<maplibre.Geographic> points =
                          selectedPoi!.getPoints() ?? [];

                      final pointIndex = await ref
                          .read(poiServiceProvider)
                          .findPoiPointIndexAtGeoPosition(
                            points,
                            event.point,
                            mapController!,
                          );

                      // Punkt wurde getroffen → Drag starten, Geometrie wird erst beim Loslassen aktualisiert
                      if (pointIndex != null) {
                        DebugService.log(
                          'MapEventLongClick: Long press on POI point, index $pointIndex, starting drag',
                        );
                        ref
                            .read(dragPoiProvider.notifier)
                            .startDraggingPointMode(selectedPoi, pointIndex);
                        /*                         mapController!.moveCamera(center: event.point);*/
                      }
                      // no point hit -> add new point and update geometry immediately, no dragging
                      else {
                        final newPoi = selectedPoi.copyWith();

                        if (newPoi.geometryType == "Polygon") {
                          newPoi.insertPointIntoPolygon(points, event.point);
                        } else {
                          points.add(event.point);
                        }

                        newPoi.setPoints(points);
                        newPoi.closePolygonIfNeeded();

                        if (newPoi.isGeometryValid()) {
                          await poiRepository.updatePoiGeomInSupabase(newPoi);
                        }

                        ref.read(selectedPoiProvider.notifier).setPoi(newPoi);
                      }
                    }
                    break;

                  // Ende MapEventLongClick()
                  case maplibre.MapEventMoveCamera(camera: final eventCamera):
                    final controller = mapController;

                    if (controller == null) {
                      break;
                    }

                    if (!ref
                            .read(dragPoiProvider.notifier)
                            .isDraggingPoiMode() &&
                        !ref
                            .read(dragPoiProvider.notifier)
                            .isDraggingPointMode()) {
                      ref
                          .read(cameraProvider.notifier)
                          .update(
                            eventCamera.center.lat,
                            eventCamera.center.lon,
                            eventCamera.zoom,
                          );
                    }

                    final isDraggingPointMode = ref
                        .read(dragPoiProvider.notifier)
                        .isDraggingPointMode();

                    final isDraggingPoiMode = ref
                        .read(dragPoiProvider.notifier)
                        .isDraggingPoiMode();

                    if (lastKnownUserLat != null && lastKnownUserLon != null) {
                      final screen = controller.toScreenLocation(
                        maplibre.Geographic(
                          lat: lastKnownUserLat!,
                          lon: lastKnownUserLon!,
                        ),
                      );

                      final newOffset = Offset(screen.dx, screen.dy);

                      if (mounted && newOffset != userMarkerOffset) {
                        setState(() {
                          userMarkerOffset = newOffset;
                        });
                      }
                    }

                    if (isDraggingPointMode) {
                      final dragState = ref.read(dragPoiProvider);

                      final dragPointPoi = ref
                          .read(dragPoiProvider.notifier)
                          .dragPointPoi();

                      final pointIndex = dragState.dragPointIndex;

                      if (dragPointPoi != null && pointIndex != null) {
                        final existingPoints = dragPointPoi.getPoints();

                        if (existingPoints != null &&
                            pointIndex >= 0 &&
                            pointIndex < existingPoints.length) {
                          final updatedPoints = List<maplibre.Geographic>.from(
                            existingPoints,
                          );

                          updatedPoints[pointIndex] = eventCamera.center;

                          final updatedPoi = dragPointPoi.copyWith();

                          updatedPoi.setPoints(updatedPoints);

                          ref
                              .read(selectedPoiProvider.notifier)
                              .setPoi(updatedPoi);
                        }
                      }
                    }

                    if (isDraggingPoiMode) {
                      final draggedPoi = ref
                          .read(dragPoiProvider.notifier)
                          .dragPoi();

                      if (draggedPoi != null) {
                        final updatedPoi = draggedPoi.copyWith(
                          location: eventCamera.center,
                        );

                        ref
                            .read(dragPoiProvider.notifier)
                            .startDraggingPoiMode(updatedPoi);
                      }
                    }

                    break;
                  case maplibre.MapEventCameraIdle():
                    if (mapController == null) return;
                    final cam = mapController?.camera;
                    if (cam != null) {
                      ref
                          .read(cameraProvider.notifier)
                          .update(cam.center.lat, cam.center.lon, cam.zoom);

                      ref
                          .read(poiSearchCenterProvider.notifier)
                          .setCenter(lat: cam.center.lat, lon: cam.center.lon);
                    }

                    if (isDraggingPointMode) {
                      final poi = ref
                          .read(dragPoiProvider.notifier)
                          .dragPointPoi()!;

                      poi.closePolygonIfNeeded();
                      if (poi.isGeometryValid()) {
                        await poiRepository.updatePoiGeomInSupabase(poi);
                      }

                      ref
                          .read(dragPoiProvider.notifier)
                          .stopDraggingPointMode();
                      ref
                          .read(selectedPoiProvider.notifier)
                          .setPoi(poi.copyWith());

                      maplibre.MapGestures.all();
                    }

                    if (isDraggingPoi) {
                      /* final poi = ref.read(dragPoiProvider.notifier).dragPoi();
                      await poiRepository.updatePoiGeomInSupabase(poi!);
                      ref.read(selectedPoiProvider.notifier).setPoi(poi);
                      ref.invalidate(visiblePoisProvider);

                      ref.read(dragPoiProvider.notifier).stopDraggingPoi();
                      maplibre.MapGestures.all(); */
                    }
                    break;

                  case maplibre.MapEventIdle():
                    break;

                  default:
                }
              },
            ),
          ),

          isPoiGeomEditMode
              // Button Edit Mode beenden anzeigen
              ? Positioned(
                  bottom: 20,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: ElevatedButton(
                      onPressed: () {
                        ref
                            .read(appStateProvider.notifier)
                            .setPoiGeomEditMode(false);
                        final poi = ref.read(selectedPoiProvider)!.copyWith();
                        ref.read(selectedPoiProvider.notifier).setPoi(poi);
                        ref.read(selectedPoiProvider.notifier).clear();
                        ref
                            .read(dragPoiProvider.notifier)
                            .stopDraggingPointMode();
                      },
                      child: Text(
                        getText(
                          'finishEditMode',
                          languageCode: languageCode,
                          countryCode: countryCode,
                        ),
                      ),
                    ),
                  ),
                )
              // !poiEditMode: Icon anzeigen
              : PoiThumbnailsLayer(
                  // onTapPoi
                  onTapPoi: (poi) {
                    /*                     DebugService.log('Poi selected from screen'); */
                    _selectPoi(poi);
                  },
                ),
          SafeArea(
            child: AnimatedPadding(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOut,
              padding: EdgeInsets.only(
                bottom: _systemOverlaysAreVisible ? 48 : 0,
              ),
              child: MapActions(
                onChangeStyle: changeStyle,
                onLocateMe: _locateMe,
                onAddPoi: () async {
                  final newPoi = await poiRepository.newPoi(
                    camera.getLocation(),
                  );
                  ref.read(selectedPoiProvider.notifier).setPoi(newPoi);
                  ref.read(appStateProvider.notifier).setAdminViewEnabled(true);
                  ref.read(appStateProvider.notifier).setPoiEditMode(true);

                  ref.invalidate(visiblePoisProvider);
                },
                onRemoveThumbnails: () {
                  ref.read(categoriesSelectionProvider.notifier).clear();
                  ref.read(searchSelectionProvider.notifier).clear();
                  ref.read(visiblePoisProvider.notifier).clear();
                },
              ),
            ),
          ),
          MapCredits(),

          // My Location Blue Dot
          if (userMarkerOffset != null)
            Positioned(
              left: userMarkerOffset!.dx - 8,
              top: userMarkerOffset!.dy - 8,
              child: Opacity(
                opacity: 0.5,
                child: Container(
                  width: 16,
                  height: 16,
                  decoration: const BoxDecoration(
                    color: Colors.blue,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),

          showPoiList
              ? Align(
                  alignment: Alignment.bottomRight,
                  child: PointerInterceptor(child: PoiListPanel()),
                )
              : const SizedBox.shrink(),

          // PoiPanel anzeigen, wenn hasSelectedPoi !& isPoiGeomEditMode
          showPoiPanel
              ? Align(
                  alignment: Alignment.bottomRight,
                  child: PointerInterceptor(
                    child: PoiPanel(
                      selectedPoi: selectedPoi,
                      onTogglePoiEditView: () {
                        ref
                            .read(appStateProvider.notifier)
                            .setPoiEditMode(!isPoiEditMode);
                      },
                    ),
                  ),
                )
              : const SizedBox.shrink(),

          if (isDraggingPoi)
            // Papierkorb
            Positioned(
              top: 50,
              left: 0,
              right: 0,
              child: Center(
                child: ElevatedButton(
                  child: Text(
                    getText(
                      'finishDragMode',
                      languageCode: languageCode,
                      countryCode: countryCode,
                    ),
                  ),
                  onPressed: () async {
                    final dragPoi = ref.read(dragPoiProvider).dragPoi;
                    if (dragPoi == null) return;

                    ref.read(dragPoiProvider.notifier).stopDraggingPoiMode();

                    ref.read(selectedPoiProvider.notifier).setPoi(dragPoi);
                    poiRepository.updatePoiGeomInSupabase(dragPoi);
                    await poiRepository.submitLocationChange(
                      poiId: dragPoi.id,
                      lat: dragPoi.location.lat,
                      lon: dragPoi.location.lon,
                      expectedLat: selectedPoi!.location.lat,
                      expectedLon: selectedPoi.location.lon,
                    );

                    maplibre.MapGestures.all();
                    ref.invalidate(visiblePoisProvider);
                  },
                ),
              ),
            ),
          if (isDraggingPointMode)
            // Show trash button when dragging a point
            Stack(
              children: [
                Positioned(
                  top: 20,
                  left: 0,
                  right: 0,

                  child: Center(
                    child: ElevatedButton(
                      onPressed: () async {
                        final confirmed = await confirmBox(
                          context,
                          getText(
                            'confirmDeletionOfPoint',
                            languageCode: languageCode,
                            countryCode: countryCode,
                          ),
                          getText(
                            'attention',
                            languageCode: languageCode,
                            countryCode: countryCode,
                          ),
                        );
                        if (confirmed) {
                          final index = ref
                              .read(dragPoiProvider)
                              .dragPointIndex;
                          final pts = List<maplibre.Geographic>.from(
                            selectedPoi!.getPoints()!,
                          );
                          pts.removeAt(index!);

                          final newPoi = selectedPoi.copyWith();
                          newPoi.setPoints(pts);

                          newPoi.closePolygonIfNeeded();

                          DebugService.log(
                            'Deleting point at index $index, new points: ${newPoi.getPoints()}',
                          );

                          ref.read(selectedPoiProvider.notifier).setPoi(newPoi);

                          if (newPoi.isGeometryValid()) {
                            await poiRepository.updatePoiGeomInSupabase(newPoi);
                          }

                          ref
                              .read(dragPoiProvider.notifier)
                              .stopDraggingPointMode();

                          maplibre.MapGestures.all();
                        }
                      },
                      child: Icon(Icons.delete, color: Colors.black, size: 32),
                    ),
                  ),
                ),
                Positioned(
                  top: 80,
                  left: 0,
                  right: 0,
                  child: Center(
                    widthFactor: 0.6,
                    child: Text(
                      getText(
                        'moveMapMessage',
                        languageCode: languageCode,
                        countryCode: countryCode,
                      ),
                      style: TextStyle(
                        color: Colors.black,
                        fontSize: 12,
                        backgroundColor: Colors.white,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ],
            ),
        ],
      );
    }
  }

  void _registerVisiblePoisListener() {
    _visiblePoisSub = ref.listenManual<List<PointOfInterest>>(
      visiblePoisProvider,
      (prev, next) {
        // next IST bereits die Liste der sichtbaren POIs
        final pois = next;

        final controller = mapController;
        if (controller == null) {
          // Controller kommt später → wir holen das nach, sobald er gesetzt ist
          return;
        }

        final cats = ref.read(categoriesSelectionProvider).selectedSlugs;

        final hasDistricts = cats.any((c) => c == 'districts');

        if (hasDistricts) {
          addDistrictsLayer();
        } else {
          removeDistrictsLayer();
        }

        final lookupQueue = ref.read(addressLookupQueueProvider.notifier);
        for (final poi in pois) {
          if (poi.address?.displayAddress() == null) {
            lookupQueue.enqueue(poi);
          }
        }
      },
    );
  }

  void _registerSelectedPoiListener() {
    _selectedPoiSub = ref.listenManual<PointOfInterest?>(selectedPoiProvider, (
      prev,
      next,
    ) async {
      // Poi de-selected
      if (next == null) {
        removePoiGeometrieLayer();
        ref.read(appStateProvider.notifier).setPoiEditMode(false);
        ref.read(appStateProvider.notifier).setPoiGeomEditMode(false);
        return;
      }

      final prevGeom = prev?.getGeoJsonGeometry();
      final nextGeom = next.getGeoJsonGeometry();

      if (prevGeom != nextGeom) {
        if (prev?.geometryType != next.geometryType) {
          addPoiGeometrieLayer(next);
        } else {
          updateMapGeometrieData(next);
        }

        updatePoiPointsData(next);
      }

      DebugService.log(
        '_registerSelectedPoiListener: Selected POI changed, checking geometry changes. Prev: ${prev?.getGeoJsonGeometry()}, Next: ${next.getGeoJsonGeometry()}, comparison result: ${prev?.getGeoJsonGeometry() == next.getGeoJsonGeometry()}',
      );

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!ref.read(dragPoiProvider.notifier).isDraggingPoiMode() &&
            !ref.read(dragPoiProvider.notifier).isDraggingPointMode()) {
          centerSelectedPoiConsideringPanel();
        }
      });
    });
  }

  late ProviderSubscription<AsyncValue<List<PointOfInterest>>> _catPoisSub;

  void _registerCategorySelectionListener() {
    _catPoisSub = ref.listenManual<AsyncValue<List<PointOfInterest>>>(
      poisForCategoriesProvider,
      (previous, next) {
        final mode = ref.read(visiblePoisMenuStateProvider).poiSelectionMode;

        if (mode != PoiSelectionMode.categories) {
          return;
        }

        next.whenData((pois) {
          ref.read(visiblePoisProvider.notifier).replaceAll(pois);
        });
      },
      fireImmediately: true,
    );
  }

  Future<String> loadStyleJson(String path) async {
    return await rootBundle.loadString(path);
  }

  Future<geo.Position?> getCurrentPosition() async {
    try {
      final serviceEnabled = await geo.Geolocator.isLocationServiceEnabled();

      if (!serviceEnabled) return null;

      var permission = await geo.Geolocator.checkPermission();

      if (permission == geo.LocationPermission.denied) {
        permission = await geo.Geolocator.requestPermission();
      }

      if (permission != geo.LocationPermission.whileInUse &&
          permission != geo.LocationPermission.always) {
        return null;
      }

      return await geo.Geolocator.getCurrentPosition(
        locationSettings: const geo.LocationSettings(
          accuracy: geo.LocationAccuracy.high,
        ),
      );
    } catch (e) {
      return null;
    }
  }

  int styleCounter = 1;
  void changeStyle() async {
    if (_isChangingStyle) return;
    if (mapController == null) return;
    _isChangingStyle = true;

    styleCounter = styleCounter == 4 ? 1 : styleCounter + 1;
    final styleString = switch (styleCounter) {
      1 => "https://stadtschreiber.duckdns.org/styles/basel-vintage/style.json",
      2 => "https://stadtschreiber.duckdns.org/styles/basel-green/style.json",
      3 => "https://stadtschreiber.duckdns.org/styles/basel-osm/style.json",
      4 => "https://stadtschreiber.duckdns.org/styles/basel-blue/style.json",
      _ => throw Exception("Invalid styleCounter"),
    };

    mapController!.setStyle(styleString);
    _isChangingStyle = false;
  }

  Future<void> addDistrictsLayer() async {
    DebugService.log('MapScreen addDistrictsLayer');

    final districts = await DistrictsRepository().loadDistricts();

    mapStyle!.addSource(
      maplibre.GeoJsonSource(
        id: 'districts-source',
        data: getGeoJSONStringFromDistricts(districts),
      ),
    );

    final fillstyle = maplibre.FillStyleLayer(
      id: 'districts-fill',
      sourceId: 'districts-source',
      paint: {
        'fill-color': 'rgba(180, 180, 180, 0.3)',
        'fill-outline-color': 'rgba(0, 0, 0, 0)',
      },
    );
    mapStyle!.addLayer(fillstyle);
    /* belowLayerId: 'railway' */
    mapStyle!.addLayer(
      maplibre.LineStyleLayer(
        id: 'districts-outline',
        sourceId: 'districts-source',
        paint: {'line-color': 'rgba(50, 50, 50, 0.3)', 'line-width': 2.0},
      ),
    );
    /*     final c = Color.fromRGBO(0, 153, 255, 0);
 */
  }

  Future<void> removeDistrictsLayer() async {
    DebugService.log('MapScreen removeDistrictsLayer');
    try {
      mapStyle!.removeLayer('districts-outline');
      mapStyle!.removeLayer('districts-fill');
    } catch (e) {
      DebugService.log("Layer not found, skipping removal.");
    }
  }

  /* 
NEWPOI
- define geometry type in poi -> add dummy source and add layer depending on geometry type (point, line, polygon)
- edit points -> update source data -> geometry on map updates
 */

  Future<void> addPoiGeometrieLayer(PointOfInterest poi) async {
    DebugService.log('MapScreen addPoiGeometrieLayer');

    _safeRemoveLayer('poi-geom-fill');
    _safeRemoveLayer('poi-geom-fill-outline');
    _safeRemoveLayer('poi-geom-line');
    _safeRemoveSource('poi-geom-source');

    final geojson = poi.getGeoJsonGeometry();
    mapStyle!.addSource(
      maplibre.GeoJsonSource(id: 'poi-geom-source', data: geojson),
    );

    final type = poi.geometryType.toLowerCase();
    if (type == "multipolygon" || type == "polygon") {
      mapStyle!.addLayer(
        maplibre.FillStyleLayer(
          id: 'poi-geom-fill',
          sourceId: 'poi-geom-source',
          paint: {'fill-color': 'rgba(180, 180, 180, 0.3)'},
        ),
      );
      mapStyle!.addLayer(
        maplibre.LineStyleLayer(
          id: 'poi-geom-fill-outline',
          sourceId: 'poi-geom-source',
          paint: {'line-color': 'rgba(50, 50, 50, 0.3)', 'line-width': 5.0},
        ),
      );
    }

    if (type == "linestring") {
      mapStyle!.addLayer(
        maplibre.LineStyleLayer(
          id: 'poi-geom-line',
          sourceId: 'poi-geom-source',
          paint: {'line-color': 'rgba(255, 0, 0, 0.3)', 'line-width': 2.0},
        ),
      );
    }
  }

  Future<void> updateMapGeometrieData(PointOfInterest selectedPoi) async {
    final newGeoJson = selectedPoi.getGeoJsonGeometry();

    mapStyle!.updateGeoJsonSource(id: 'poi-geom-source', data: newGeoJson);
  }

  Future<void> removePoiGeometrieLayer() async {
    try {
      mapStyle!.removeLayer('poi-geom-fill');
      mapStyle!.removeLayer('poi-geom-fill-outline');
      mapStyle!.removeLayer('poi-geom-line');
      mapStyle!.removeSource('poi-geom-source');
    } catch (e) {
      DebugService.log("Layer not found, skipping removal.");
    }
    mapController!.moveCamera(
      center: mapController!.camera!.center,
      zoom: mapController!.camera!.zoom + 0.00000001,
    );
  }

  Future<void> addPoiPointsLayer(PointOfInterest poi) async {
    _safeRemoveLayer('poi-points');
    _safeRemoveSource('poi-points-source');

    final points = poi.getPoints();
    if (points == null || points.isEmpty) return;

    final geojson = poi.getPointsGeoJson();

    mapStyle!.addSource(
      maplibre.GeoJsonSource(id: 'poi-points-source', data: geojson!),
    );

    if (poi.geometryType == "polygon" ||
        poi.geometryType == "multipolygon" ||
        poi.geometryType == "linestring") {
      mapStyle!.addLayer(
        maplibre.CircleStyleLayer(
          id: 'poi-points-fill',
          sourceId: 'poi-points-source',
          paint: {
            'circle-radius': 6.0,
            'circle-color': '#ff0000',
            'circle-stroke-width': 2.0,
            'circle-stroke-color': '#ffffff',
          },
        ),
      );
    }
  }

  /// Update the geometry of the poi in the database and on the map after editing points
  Future<void> updatePoiPointsData(PointOfInterest poi) async {
    final newGeoJson = poi.getPointsGeoJson();
    if (newGeoJson != null && mapStyle != null) {
      mapStyle!.updateGeoJsonSource(id: 'poi-points-source', data: newGeoJson);
    }
  }

  Future<void> removePoiPointsLayer() async {
    _safeRemoveLayer('poi-points-fill');
    _safeRemoveSource('poi-points-source');

    mapController!.moveCamera(
      center: mapController!.camera!.center,
      zoom: mapController!.camera!.zoom + 0.00000001,
    );
  }

  /// sets selectedPoi and opens the panel in PoiPanelState and adds the geometry layer for the selected poi (if poi has geometry)
  void _selectPoi(PointOfInterest poi) {
    ref.read(selectedPoiProvider.notifier).setPoi(poi);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      centerSelectedPoiConsideringPanel();
    });
    addPoiGeometrieLayer(poi);
  }

  Future<void> centerSelectedPoiConsideringPanel() async {
    final panelHeight = ref.read(appStateProvider).panelHeight;
    if (mapController == null) return;
    final dragPoi = ref.read(dragPoiProvider.notifier).isDraggingPoiMode();
    if (dragPoi) return;

    final poi = ref.read(selectedPoiProvider);
    if (poi == null) return;
    final screenSize = MediaQuery.of(context).size;

    final halfWidth = screenSize.width / 2;

    final isCompact = screenSize.width < AppBreakpoints.compact;

    final screenTop = mapController!.toLngLat(Offset(halfWidth, 0)).lat;
    final screenBottom = mapController!
        .toLngLat(Offset(halfWidth, screenSize.height))
        .lat;
    final mapScreenBottom = mapController!
        .toLngLat(Offset(halfWidth, (screenSize.height - panelHeight)))
        .lat;

    double distanceMapCentertoScreenCenter;
    if (isCompact) {
      distanceMapCentertoScreenCenter =
          (screenTop - mapScreenBottom) / 2 - (screenTop - screenBottom) / 2;
    } else {
      distanceMapCentertoScreenCenter = 0;
    }
    try {
      await mapController!.animateCamera(
        center: maplibre.Geographic(
          lat: poi.location.y + distanceMapCentertoScreenCenter,
          lon: poi.location.x,
        ),
        nativeDuration: const Duration(milliseconds: 200),
      );
    } catch (e) {
      DebugService.log(
        "centerSelectedPoiConsideringPanel: ⚠️ Camera animation cancelled: $e",
      );
    }
  }

  void updateUserLocationOnMap(geo.Position pos) {
    lastKnownUserLat = pos.latitude;
    lastKnownUserLon = pos.longitude;

    if (mapController == null) return;
    final screen = mapController!.toScreenLocation(
      maplibre.Geographic(lat: pos.latitude, lon: pos.longitude),
    );

    setState(() {
      userMarkerOffset = Offset(screen.dx, screen.dy);
    });
  }

  Future<void> _locateMe() async {
    final controller = mapController;

    if (controller == null) {
      throw StateError('Kartencontroller noch nicht verfügbar');
    }

    double? lat = lastKnownUserLat;
    double? lon = lastKnownUserLon;

    if (lat == null || lon == null) {
      final pos = await getCurrentPosition();

      if (pos == null) {
        throw StateError('Keine Standortposition verfügbar');
      }

      lat = pos.latitude;
      lon = pos.longitude;
    }

    try {
      await controller.moveCamera(
        center: maplibre.Geographic(lat: lat, lon: lon),
      );
    } catch (e, stackTrace) {
      Error.throwWithStackTrace(
        Exception('Fehler beim Zentrieren der Karte: $e'),
        stackTrace,
      );
    }
  }

  void _safeRemoveLayer(String id) {
    try {
      mapStyle?.removeLayer(id);
      DebugService.log("Removed layer: $id");
    } catch (e) {
      DebugService.log("ERROR removing layer '$id': $e");
    }
  }

  void _safeRemoveSource(String id) {
    try {
      mapStyle?.removeSource(id);
      DebugService.log("Removed source: $id");
    } catch (e) {
      DebugService.log("ERROR removing source '$id': $e");
    }
  }

  Future<void> _startLocationTracking() async {
    final serviceEnabled = await geo.Geolocator.isLocationServiceEnabled();

    if (!serviceEnabled) {
      return;
    }

    var permission = await geo.Geolocator.checkPermission();

    if (permission == geo.LocationPermission.denied) {
      permission = await geo.Geolocator.requestPermission();
    }

    if (permission == geo.LocationPermission.denied ||
        permission == geo.LocationPermission.deniedForever) {
      return;
    }

    if (!mounted) return;

    _positionSubscription =
        geo.Geolocator.getPositionStream(
          locationSettings: const geo.LocationSettings(
            accuracy: geo.LocationAccuracy.high,
            distanceFilter: 5,
          ),
        ).listen((pos) {
          if (!mounted) return;
          updateUserLocationOnMap(pos);
        }, onError: (Object error) {});
  }
}
