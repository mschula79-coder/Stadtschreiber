import 'package:maplibre/maplibre.dart' as maplibre;
import '../services/geo_service.dart';
import 'package:stadtschreiber/models/poi.dart';
import 'package:stadtschreiber/repositories/poi_repository.dart';
import 'package:stadtschreiber/services/debug_service.dart';

class PoiService {
  PoiService(this.repo);

  final PoiRepository repo;

  Future<PointOfInterest> checkForDuplicates(PointOfInterest poi) async {
    // -1 => from OSM Overpass query
    if (poi.id == '-1') {
      final existing = await repo.loadPoiByOSMId(poi.osmId!);
      final fresh = existing ?? await repo.saveOSMPoiToSupabase(poi);
      return fresh;
    }

    // POI existiert bereits → NICHT Adresse laden!
    // Adresse wird über die Queue geladen.
    final fresh = await repo.loadPoiById(poi.id);
    return fresh!;
  }

  Future<int?> findPoiPointIndexAtGeoPosition(
    List<maplibre.Geographic> points,
    maplibre.Geographic tapGeo,
    maplibre.MapController controller,
  ) async {
    final zoom = controller.camera!.zoom;
    final lat = tapGeo.lat;

    final hitRadiusMeters = geoHitRadiusMeters(
      lat: lat,
      zoom: zoom,
      pixelRadius: 12.0,
    );

    DebugService.log(
      'PoiController.findPoiPointIndexAtGeoPosition - tapGeo: $tapGeo, zoom: $zoom, hitRadiusMeters: $hitRadiusMeters',
    );


    for (int i = 0; i < points.length; i++) {
      
      final d = geoDistanceMeters(points[i], tapGeo);
      
      DebugService.log(
        'Checking point index $i at ${points[i]} - distance to tap: $d meters',
      );

      if (d <= hitRadiusMeters) {
        return i;
      }
    }

    return null;
  }
}
