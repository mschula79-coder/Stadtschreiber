import 'package:maplibre/maplibre.dart';
import 'package:stadtschreiber/models/address.dart';
import 'package:stadtschreiber/models/article_entry.dart';
import 'package:stadtschreiber/models/history_entry.dart';
import 'package:stadtschreiber/models/image_entry.dart';
import 'package:stadtschreiber/models/poi.dart';
import 'package:stadtschreiber/models/poi_feature_node.dart';
import 'package:stadtschreiber/models/poi_metadata.dart';
import 'package:stadtschreiber/models/search_progress.dart';
import 'package:stadtschreiber/provider/search_provider.dart';
import 'package:stadtschreiber/services/debug_service.dart';
import 'package:stadtschreiber/utils/osm_utils.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'dart:math' as math;

class PoiRepository {
  final SupabaseClient supabase = Supabase.instance.client;

  int _lastRequestId = 0;

  Future<List<PointOfInterest>> loadPoisforSelectedCategories(
    List<String> selectedCategories,
  ) async {
    final selectedSlugs = selectedCategories
        .map((slug) => slug.trim())
        .where((slug) => slug.isNotEmpty)
        .toSet();

    if (selectedSlugs.isEmpty) {
      return const <PointOfInterest>[];
    }

    final categoryRows = await supabase
        .from('categories')
        .select('id, slug')
        .eq('is_active', true);

    final categoriesById = <String, String>{};
    final categoryIdsBySlug = <String, String>{};

    for (final row in categoryRows) {
      final id = row['id'] as String;
      final slug = row['slug'] as String;

      categoriesById[id] = slug;
      categoryIdsBySlug[slug] = id;
    }

    final selectedCategoryIds = selectedSlugs
        .map((slug) => categoryIdsBySlug[slug])
        .whereType<String>()
        .toSet();

    if (selectedCategoryIds.isEmpty) {
      return const <PointOfInterest>[];
    }

    const pageSize = 500;

    final categoryRelations = <Map<String, dynamic>>[];

    for (var offset = 0; ; offset += pageSize) {
      final batch = await supabase
          .from('category_relations')
          .select('parent_id, child_id')
          .order('parent_id')
          .order('child_id')
          .range(offset, offset + pageSize - 1);

      categoryRelations.addAll(batch);

      if (batch.length < pageSize) {
        break;
      }
    }

    final childrenByParent = <String, Set<String>>{};

    for (final relation in categoryRelations) {
      final parentId = relation['parent_id'] as String;
      final childId = relation['child_id'] as String;

      if (!categoriesById.containsKey(parentId) ||
          !categoriesById.containsKey(childId)) {
        continue;
      }

      childrenByParent.putIfAbsent(parentId, () => <String>{}).add(childId);
    }

    final expandedCategoryIds = <String>{...selectedCategoryIds};

    final pendingIds = <String>[...selectedCategoryIds];

    while (pendingIds.isNotEmpty) {
      final parentId = pendingIds.removeLast();

      final children = childrenByParent[parentId] ?? <String>{};

      for (final childId in children) {
        if (expandedCategoryIds.add(childId)) {
          pendingIds.add(childId);
        }
      }
    }

    final categoryIds = expandedCategoryIds.toList(growable: false);

    final poiIds = <String>{};

    const categoryBatchSize = 100;

    for (
      var start = 0;
      start < categoryIds.length;
      start += categoryBatchSize
    ) {
      final end = start + categoryBatchSize < categoryIds.length
          ? start + categoryBatchSize
          : categoryIds.length;

      final batchCategoryIds = categoryIds.sublist(start, end);

      for (var offset = 0; ; offset += pageSize) {
        final batch = await supabase
            .from('poi_categories_relations')
            .select('poi_id, category_id')
            .inFilter('category_id', batchCategoryIds)
            .order('poi_id')
            .order('category_id')
            .range(offset, offset + pageSize - 1);

        for (final row in batch) {
          final poiId = row['poi_id'] as String;
          poiIds.add(poiId);
        }

        if (batch.length < pageSize) {
          break;
        }
      }
    }

    if (poiIds.isEmpty) {
      return const <PointOfInterest>[];
    }

    final poiIdList = poiIds.toList(growable: false);

    final pois = <PointOfInterest>[];

    const poiBatchSize = 200;

    for (var start = 0; start < poiIdList.length; start += poiBatchSize) {
      final end = start + poiBatchSize < poiIdList.length
          ? start + poiBatchSize
          : poiIdList.length;

      final batchIds = poiIdList.sublist(start, end);

      final rows = await supabase
          .from('pois')
          .select('''
          *,
          poi_categories_relations(
            categories(
              slug
            )
          )
        ''')
          .inFilter('id', batchIds)
          .eq('moderation_hidden', false);

      pois.addAll(
        rows.map<PointOfInterest>((row) => _poiFromSupabaseWithCategories(row)),
      );
    }

    pois.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

    return List<PointOfInterest>.unmodifiable(pois);
  }

  PointOfInterest _poiFromSupabaseWithCategories(Map<String, dynamic> row) {
    final relations =
        row['poi_categories_relations'] as List<dynamic>? ?? const <dynamic>[];

    final categorySlugs = <String>{};

    for (final relation in relations) {
      if (relation is! Map) {
        continue;
      }

      final category = relation['categories'];

      if (category is! Map) {
        continue;
      }

      final slug = category['slug']?.toString().trim();

      if (slug != null && slug.isNotEmpty) {
        categorySlugs.add(slug);
      }
    }

    final poiData = Map<String, dynamic>.from(row);

    poiData['categories'] = categorySlugs.toList(growable: false);

    return PointOfInterest.fromSupabase(poiData);
  }

  Future<List<PointOfInterest>> loadTopNPois({
    required String categoryId,
    required String criterionId,
    required double limit,
  }) async {
    if (categoryId.trim().isEmpty || criterionId.trim().isEmpty) {
      return const <PointOfInterest>[];
    }

    if (limit.isNaN || limit <= 0) {
      return const <PointOfInterest>[];
    }

    final ratingRows = <Map<String, dynamic>>[];

    const pageSize = 500;

    for (var offset = 0; ; offset += pageSize) {
      final batch = await supabase
          .from('poi_ratings_bayesian')
          .select()
          .eq('criterion_id', criterionId)
          .range(offset, offset + pageSize - 1);

      ratingRows.addAll(batch);

      if (batch.length < pageSize) {
        break;
      }
    }

    if (ratingRows.isEmpty) {
      return const <PointOfInterest>[];
    }

    final ratingsByPoiId = <String, Map<String, dynamic>>{
      for (final row in ratingRows)
        if (row['poi_id'] != null) row['poi_id'].toString(): row,
    };

    if (ratingsByPoiId.isEmpty) {
      return const <PointOfInterest>[];
    }

    final matchingPoiIds = <String>{};

    for (var offset = 0; ; offset += pageSize) {
      final batch = await supabase
          .from('poi_categories_relations')
          .select('poi_id')
          .eq('category_id', categoryId)
          .range(offset, offset + pageSize - 1);

      for (final row in batch) {
        final poiId = row['poi_id']?.toString();

        if (poiId != null && ratingsByPoiId.containsKey(poiId)) {
          matchingPoiIds.add(poiId);
        }
      }

      if (batch.length < pageSize) {
        break;
      }
    }

    if (matchingPoiIds.isEmpty) {
      return const <PointOfInterest>[];
    }

    final poiIds = matchingPoiIds.toList(growable: false);

    final pois = <PointOfInterest>[];

    const batchSize = 200;

    for (var start = 0; start < poiIds.length; start += batchSize) {
      final end = start + batchSize < poiIds.length
          ? start + batchSize
          : poiIds.length;

      final batchIds = poiIds.sublist(start, end);

      final poiRows = await supabase
          .from('pois')
          .select('''
          *,
          poi_categories_relations(
            categories(
              slug
            )
          )
        ''')
          .inFilter('id', batchIds)
          .eq('moderation_hidden', false);

      pois.addAll(
        poiRows.map<PointOfInterest>(
          (row) => _poiFromSupabaseWithCategories(row),
        ),
      );
    }

    double bayesScore(Map<String, dynamic> row) {
      final averageRating = (row['avg_rating'] as num?)?.toDouble() ?? 0.0;

      final ratingCount = (row['rating_count'] as num?)?.toDouble() ?? 0.0;

      final globalAverage = (row['global_avg'] as num?)?.toDouble() ?? 0.0;

      final minimumCount = (row['m'] as num?)?.toDouble() ?? 0.0;

      final denominator = ratingCount + minimumCount;

      if (denominator <= 0) {
        return 0.0;
      }

      return (ratingCount / denominator) * averageRating +
          (minimumCount / denominator) * globalAverage;
    }

    pois.sort((first, second) {
      final firstRating = ratingsByPoiId[first.id];
      final secondRating = ratingsByPoiId[second.id];

      final firstScore = firstRating == null ? 0.0 : bayesScore(firstRating);

      final secondScore = secondRating == null ? 0.0 : bayesScore(secondRating);

      final comparison = secondScore.compareTo(firstScore);

      if (comparison != 0) {
        return comparison;
      }

      return first.name.compareTo(second.name);
    });

    if (limit.isInfinite) {
      return List<PointOfInterest>.unmodifiable(pois);
    }

    return List<PointOfInterest>.unmodifiable(pois.take(limit.toInt()));
  }

  // TODO Change request (nur für adressensuche?)
  Future<PointOfInterest> saveOSMPoiToSupabase(PointOfInterest poi) async {
    final originalId = poi.id;
    final originalNewPoi = poi.newPoi;

    final categorySlugs = <String>{...?poi.categories}
        .map((slug) => slug.trim())
        .where((slug) => slug.isNotEmpty)
        .toList(growable: false);

    final map = Map<String, dynamic>.from(poi.toMap());

    map.remove('id');
    map.remove('categories');

    String? createdPoiId;

    try {
      final result = await supabase
          .from('pois')
          .insert(map)
          .select('id')
          .single();

      createdPoiId = result['id'] as String;

      await updatePoiCategories(poiId: createdPoiId, categories: categorySlugs);

      poi.id = createdPoiId;
      poi.newPoi = true;

      DebugService.log('Neuer POI gespeichert: $createdPoiId');

      return poi;
    } catch (error) {
      poi.id = originalId;
      poi.newPoi = originalNewPoi;

      if (createdPoiId != null) {
        try {
          await supabase.from('pois').delete().eq('id', createdPoiId);
        } catch (cleanupError) {
          DebugService.log(
            'Fehler beim Bereinigen des POI $createdPoiId: $cleanupError',
          );
        }
      }

      rethrow;
    }
  }

  Future<void> deletePoi(String id) async {
    await submitPoiDeletion(poiId: id);
  }

  // TODO submitCategoryChange im UI aufrufen statt updatePoiCategories und replace_poi_categories
  Future<void> updatePoiCategories({
    required String poiId,
    required List<String> categories,
  }) async {
    final normalizedPoiId = poiId.trim();

    if (normalizedPoiId.isEmpty) {
      throw ArgumentError.value(poiId, 'poiId');
    }

    final normalizedCategories = categories
        .map((slug) => slug.trim())
        .where((slug) => slug.isNotEmpty)
        .toSet()
        .toList(growable: false);

    await supabase.rpc(
      'replace_poi_categories',
      params: {
        'p_poi_id': normalizedPoiId,
        'p_category_slugs': normalizedCategories,
      },
    );
  }

  Future<PointOfInterest> updatePoiCategory({
    required PointOfInterest poi,
    required String category,
    required bool enabled,
  }) async {
    final normalizedSlug = category.trim();

    if (normalizedSlug.isEmpty) {
      throw ArgumentError.value(category, 'category');
    }

    final currentCategories = await loadCategorySlugsForPoi(poi.id);

    final updatedCategories = <String>{...currentCategories};

    if (enabled) {
      updatedCategories.add(normalizedSlug);
    } else {
      updatedCategories.remove(normalizedSlug);
    }

    await updatePoiCategories(
      poiId: poi.id,
      categories: updatedCategories.toList(growable: false),
    );

    final savedCategories = await loadCategorySlugsForPoi(poi.id);

    return poi.copyWith(categories: savedCategories);
  }

  Future<void> updatePoiDataInSupabase({
    required String id,
    String? name,
    String? history,
    bool clearFeaturedImage = false,
    List<ArticleEntry>? articles,
    List<HistoryEntry>? historyEntries,
    PoiMetadata? metadata,
    String? description,
    List<ImageEntry>? images,
  }) async {
    final updateData = <String, dynamic>{};

    if (name != null) {
      updateData['name'] = name;
    }

    if (history != null) {
      updateData['history'] = history;
    }

    if (articles != null) {
      updateData['articles'] = articles
          .map((article) => article.toJson())
          .toList(growable: false);
    }

    if (historyEntries != null) {
      updateData['history'] = historyEntries
          .map((entry) => entry.toJson())
          .toList(growable: false);
    }

    if (metadata != null) {
      updateData['metadata'] = metadata.toJson();
    }

    if (description != null) {
      updateData['description'] = description;
    }

    if (images != null) {
      updateData['images'] = images
          .map((image) => image.toJson())
          .toList(growable: false);
    }

    if (updateData.isEmpty) {
      return;
    }

    await supabase.from('pois').update(updateData).eq('id', id);
  }

  Future<void> updatePoiGeomInSupabase(PointOfInterest poi) async {
    await supabase
        .from('pois')
        .update({
          'geom_area': poi.geomArea,
          'lat': poi.location.lat,
          'lon': poi.location.lon,
        })
        .eq('id', poi.id);

    DebugService.log(
      'updatePoiGeomInSupabase name: ${poi.name} geom_area: ${poi.geomArea} label_location: ${poi.location}',
    );
  }

  Future<PointOfInterest?> loadPoiById(String id) async {
    final result = await supabase
        .from('pois')
        .select('''
        *,
        poi_categories_relations(
          categories(
            slug
          )
        )
      ''')
        .eq('id', id)
        .eq('moderation_hidden', false)
        .maybeSingle();

    if (result == null) {
      return null;
    }

    return _poiFromSupabaseWithCategories(result);
  }

  Future<List<PointOfInterest>> searchSupabasePoisByName(
    String query,
    double lat,
    double lon,
    double radiusKm,
  ) async {
    if (query.trim().isEmpty) {
      return const <PointOfInterest>[];
    }

    if (!lat.isFinite ||
        !lon.isFinite ||
        !radiusKm.isFinite ||
        lat < -90 ||
        lat > 90 ||
        lon < -180 ||
        lon > 180 ||
        radiusKm <= 0) {
      throw ArgumentError('Ungültige Suchkoordinaten oder Suchradius');
    }

    const debounceDuration = Duration(milliseconds: 500);

    final currentRequestId = ++_lastRequestId;

    await Future<void>.delayed(debounceDuration);

    if (currentRequestId != _lastRequestId) {
      return const <PointOfInterest>[];
    }

    final safeQuery = query.trim();

    final latDelta = radiusKm / 110.574;
    final lonDelta = radiusKm / (111.320 * math.cos(lat * math.pi / 180));

    final minLat = lat - latDelta;
    final maxLat = lat + latDelta;
    final minLon = lon - lonDelta;
    final maxLon = lon + lonDelta;

    const poiSelect = '''
    *,
    poi_categories_relations(
      categories(
        slug
      )
    )
  ''';

    final response = await supabase
        .from('pois')
        .select(poiSelect)
        .ilike('name', '%$safeQuery%')
        .eq('moderation_hidden', false)
        .gte('lat', minLat)
        .lte('lat', maxLat)
        .gte('lon', minLon)
        .lte('lon', maxLon)
        .order('name');

    if (currentRequestId != _lastRequestId) {
      return const <PointOfInterest>[];
    }

    return response
        .map<PointOfInterest>((row) => _poiFromSupabaseWithCategories(row))
        .toList(growable: false);
  }

  Future<List<PointOfInterest>> searchPoisByAddress(
    String query,
    double latitude,
    double longitude,
    double radiusKm, {
    void Function(SearchProgress progress)? onProgressChanged,
  }) async {
    final normalizedQuery = query.trim();

    if (normalizedQuery.isEmpty) {
      return const <PointOfInterest>[];
    }

    if (!latitude.isFinite ||
        !longitude.isFinite ||
        !radiusKm.isFinite ||
        latitude < -90 ||
        latitude > 90 ||
        longitude < -180 ||
        longitude > 180 ||
        radiusKm <= 0) {
      throw ArgumentError('Ungültige Suchkoordinaten oder Suchradius');
    }

    final currentRequestId = ++_lastRequestId;

    onProgressChanged?.call(SearchProgress.stadtschreiber);

    final supabasePois = await _searchPoisByAddressInSupabase(
      normalizedQuery,
      latitude,
      longitude,
      radiusKm,
    );

    if (currentRequestId != _lastRequestId) {
      return const <PointOfInterest>[];
    }

    if (supabasePois.isNotEmpty) {
      return List<PointOfInterest>.unmodifiable(supabasePois);
    }

    onProgressChanged?.call(SearchProgress.openStreetMap);

    final overpassPois = await _searchPoisByAddressInOverpass(
      query: normalizedQuery,
      latitude: latitude,
      longitude: longitude,
      radiusKm: radiusKm,
    );

    if (currentRequestId != _lastRequestId) {
      return const <PointOfInterest>[];
    }

    return List<PointOfInterest>.unmodifiable(overpassPois);
  }

  Future<List<PointOfInterest>> _searchPoisByAddressInSupabase(
    String query,
    double latitude,
    double longitude,
    double radiusKm,
  ) async {
    final addressParts = _parseAddressQuery(query);

    final latDelta = radiusKm / 110.574;
    final lonDelta = radiusKm / (111.320 * math.cos(latitude * math.pi / 180));

    final minLat = (latitude - latDelta).clamp(-90.0, 90.0);
    final maxLat = (latitude + latDelta).clamp(-90.0, 90.0);
    final minLon = longitude - lonDelta;
    final maxLon = longitude + lonDelta;

    const poiSelect = '''
    *,
    poi_categories_relations(
      categories(
        slug
      )
    )
  ''';

    final response = addressParts.houseNumber != null
        ? await supabase
              .from('pois')
              .select(poiSelect)
              .ilike('street', '%${addressParts.street}%')
              .ilike('house_number', '%${addressParts.houseNumber}%')
              .eq('moderation_hidden', false)
              .gte('lat', minLat)
              .lte('lat', maxLat)
              .gte('lon', minLon)
              .lte('lon', maxLon)
              .order('name')
        : await supabase
              .from('pois')
              .select(poiSelect)
              .or(
                'street.ilike.*${_escapePostgrestFilterValue(query)}*,'
                'house_number.ilike.*${_escapePostgrestFilterValue(query)}*,'
                'postcode.ilike.*${_escapePostgrestFilterValue(query)}*,'
                'city.ilike.*${_escapePostgrestFilterValue(query)}*,'
                'district.ilike.*${_escapePostgrestFilterValue(query)}*,'
                'country.ilike.*${_escapePostgrestFilterValue(query)}*',
              )
              .eq('moderation_hidden', false)
              .gte('lat', minLat)
              .lte('lat', maxLat)
              .gte('lon', minLon)
              .lte('lon', maxLon)
              .order('name');

    return response
        .map<PointOfInterest>((row) => _poiFromSupabaseWithCategories(row))
        .toList(growable: false);
  }

  ({String street, String? houseNumber}) _parseAddressQuery(String query) {
    final normalizedQuery = query.trim().replaceAll(RegExp(r'\s+'), ' ');

    final match = RegExp(
      r'^(.*?)[,\s]+(\d+[a-zA-Z]?(?:[-/]\d+[a-zA-Z]?)?)$',
    ).firstMatch(normalizedQuery);

    if (match == null) {
      return (street: normalizedQuery, houseNumber: null);
    }

    final street = match.group(1)?.trim() ?? '';
    final houseNumber = match.group(2)?.trim();

    if (street.isEmpty || houseNumber == null || houseNumber.isEmpty) {
      return (street: normalizedQuery, houseNumber: null);
    }

    return (street: street, houseNumber: houseNumber);
  }

  String _escapePostgrestFilterValue(String value) {
    return value
        .replaceAll('\\', '\\\\')
        .replaceAll(',', '\\,')
        .replaceAll('(', '\\(')
        .replaceAll(')', '\\)');
  }

  Future<List<PointOfInterest>> _searchPoisByAddressInOverpass({
    required String query,
    required double latitude,
    required double longitude,
    required double radiusKm,
  }) async {
    final addressParts = _parseAddressQuery(query);

    final street = addressParts.street.trim();
    final houseNumber = addressParts.houseNumber?.trim();

    if (street.length < 3) {
      return const <PointOfInterest>[];
    }

    final osmResult = await searchNearbyStreetBuildings(
      searchTerm: street,
      houseNumber: houseNumber,
      lat: latitude,
      lon: longitude,
      radiusKm: radiusKm,
    );

    final pois = (osmResult as Iterable<dynamic>)
        .whereType<Map>()
        .map<PointOfInterest>(
          (row) => PointOfInterest.fromOSM(Map<String, dynamic>.from(row)),
        )
        .toList(growable: false);

    return pois
        .where(
          (poi) => _isWithinSearchRadius(
            poi.location.lat,
            poi.location.lon,
            latitude,
            longitude,
            radiusKm,
          ),
        )
        .toList(growable: false);
  }

  bool _isWithinSearchRadius(
    double poiLat,
    double poiLon,
    double centerLat,
    double centerLon,
    double radiusKm,
  ) {
    if (!poiLat.isFinite ||
        !poiLon.isFinite ||
        !centerLat.isFinite ||
        !centerLon.isFinite) {
      return false;
    }

    const earthRadiusKm = 6371.0;

    final lat1 = centerLat * math.pi / 180;
    final lat2 = poiLat * math.pi / 180;

    final deltaLat = (poiLat - centerLat) * math.pi / 180;
    final deltaLon = (poiLon - centerLon) * math.pi / 180;

    final a =
        math.pow(math.sin(deltaLat / 2), 2) +
        math.cos(lat1) * math.cos(lat2) * math.pow(math.sin(deltaLon / 2), 2);

    final distanceKm =
        2 * earthRadiusKm * math.asin(math.sqrt(a.clamp(0.0, 1.0)));

    return distanceKm <= radiusKm;
  }

  Future<void> updatePoiAddressInSupabase(String id, Address address) async {
    await supabase
        .from('pois')
        .update({
          'street': address.street,
          'house_number': address.houseNumber,
          'postcode': address.postcode,
          'city': address.city,
          'district': address.district,
          'country': address.country,
        })
        .eq('id', id)
        .eq('moderation_hidden', false);
  }

  Future<List<PointOfInterest>> searchPoisOverpass(
    String query,
    double lat,
    double lon,
    PoiSearchMode mode,
    double radiusKm,
  ) async {
    final normalizedQuery = query.trim();

    if (normalizedQuery.isEmpty) {
      return const <PointOfInterest>[];
    }

    if (!lat.isFinite ||
        !lon.isFinite ||
        !radiusKm.isFinite ||
        lat < -90 ||
        lat > 90 ||
        lon < -180 ||
        lon > 180 ||
        radiusKm <= 0) {
      throw ArgumentError('Ungültige Suchkoordinaten oder Suchradius');
    }

    List<PointOfInterest> filterByRadius(List<PointOfInterest> pois) {
      return List<PointOfInterest>.unmodifiable(
        pois.where(
          (poi) => _isWithinSearchRadius(
            poi.location.lat,
            poi.location.lon,
            lat,
            lon,
            radiusKm,
          ),
        ),
      );
    }

    if (mode == PoiSearchMode.osmtag) {
      final cleanedQuery = normalizedQuery
          .replaceFirst(RegExp(r'^osm\s+tag\s+', caseSensitive: false), '')
          .trim();

      if (cleanedQuery.isEmpty) {
        return const <PointOfInterest>[];
      }

      final osmResult = await searchNearbyOverpassTag(
        lat: lat,
        lon: lon,
        cleanedQuery: cleanedQuery,
        radiusKm: radiusKm,
      );

      final pois = (osmResult as Iterable<dynamic>)
          .map<PointOfInterest>(
            (row) =>
                PointOfInterest.fromOSM(Map<String, dynamic>.from(row as Map)),
          )
          .toList(growable: false);

      return filterByRadius(pois);
    }

    if (mode == PoiSearchMode.osmname) {
      final cleanedQuery = normalizedQuery
          .replaceFirst(RegExp(r'^osmn\s+', caseSensitive: false), '')
          .trim();

      if (cleanedQuery.isEmpty) {
        return const <PointOfInterest>[];
      }

      final osmResult = await searchNearbyOverpassName(
        lat: lat,
        lon: lon,
        searchTerm: cleanedQuery,
        radiusKm: radiusKm,
      );

      final pois = (osmResult as Iterable<dynamic>)
          .map<PointOfInterest>(
            (row) =>
                PointOfInterest.fromOSM(Map<String, dynamic>.from(row as Map)),
          )
          .toList(growable: false);

      return filterByRadius(pois);
    }

    if (normalizedQuery.toLowerCase().startsWith('osmb ')) {
      final cleanedQuery = normalizedQuery.substring(5).trim();

      if (cleanedQuery.length < 3) {
        return const <PointOfInterest>[];
      }

      final osmResult = await searchNearbyStreetBuildings(
        searchTerm: cleanedQuery,
        lat: lat,
        lon: lon,
        radiusKm: radiusKm,
      );

      final pois = (osmResult as Iterable<dynamic>)
          .map<PointOfInterest>(
            (row) =>
                PointOfInterest.fromOSM(Map<String, dynamic>.from(row as Map)),
          )
          .toList(growable: false);

      return filterByRadius(pois);
    }

    final response = await supabase.rpc(
      'pois_search_with_distance_and_address',
      params: {'q': normalizedQuery, 'lat_input': lat, 'lon_input': lon},
    );

    final pois = (response as Iterable<dynamic>)
        .map<PointOfInterest>(
          (row) => PointOfInterest.fromSupabase(
            Map<String, dynamic>.from(row as Map),
          ),
        )
        .toList(growable: false);

    return filterByRadius(pois);
  }

  Future<PointOfInterest> newPoi(Geographic location) async {
    final result = await supabase
        .from('pois')
        .insert({
          'name': 'newPOI',
          'lat': location.lat,
          'lon': location.lon,
          'featured_image_url': '',
        })
        .select()
        .single();

    final newId = result['id'] as String;

    return PointOfInterest(
      id: newId,
      name: 'newPOI',
      location: location,
      categories: const [],
      articles: const [],
      historyEntries: const [],
      metadata: PoiMetadata(),
      geometryType: 'point',
      newPoi: true,
      images: const [],
    );
  }

  Future<List<ImageEntry>> setPoiFeaturedImage({
    required String poiId,
    required String imageUrl,
  }) async {
    final response = await supabase.rpc(
      'set_poi_featured_image',
      params: {'p_poi_id': poiId, 'p_image_url': imageUrl},
    );

    return (response as List)
        .map(
          (image) =>
              ImageEntry.fromJson(Map<String, dynamic>.from(image as Map)),
        )
        .toList(growable: false);
  }

  Future<String> reviewFeaturedImageChange({
    required String requestId,
    required bool approve,
    String? comment,
  }) async {
    final normalizedRequestId = requestId.trim();

    if (normalizedRequestId.isEmpty) {
      throw ArgumentError.value(requestId, 'requestId');
    }

    final response = await supabase.rpc(
      'review_featured_image_change',
      params: {
        'p_request_id': normalizedRequestId,
        'p_approve': approve,
        'p_comment': comment,
      },
    );

    return response as String;
  }

  Future<String> submitFeaturedImageChange({
    required String poiId,
    required String imageUrl,
    String? reason,
  }) async {
    final response = await supabase.rpc(
      'submit_featured_image_change',
      params: {'p_poi_id': poiId, 'p_image_url': imageUrl, 'p_reason': reason},
    );

    return response as String;
  }

  Future<PointOfInterest?> loadPoiByOSMId(int osmId) async {
    final result = await supabase
        .from('pois')
        .select('''
        *,
        poi_categories_relations(
          categories(
            slug
          )
        )
      ''')
        .eq('osm_id', osmId)
        .eq('moderation_hidden', false)
        .maybeSingle();

    if (result == null) {
      return null;
    }

    return _poiFromSupabaseWithCategories(result);
  }

  Future<List<PointOfInterest>> loadPoisWithinRadius({
    required double lat,
    required double lon,
    required double radiusKm,
    required Set<String> categorySlugs,
    required Set<String> featureSlugs,
  }) async {
    if (categorySlugs.isEmpty) {
      return const <PointOfInterest>[];
    }

    final normalizedCategorySlugs = categorySlugs
        .map((slug) => slug.trim())
        .where((slug) => slug.isNotEmpty)
        .toSet();

    final normalizedFeatureSlugs = featureSlugs
        .map((slug) => slug.trim())
        .where((slug) => slug.isNotEmpty)
        .toSet();

    if (normalizedCategorySlugs.isEmpty) {
      return const <PointOfInterest>[];
    }

    final response = await supabase.rpc(
      'search_pois_by_radius',
      params: {
        'p_lat': lat,
        'p_lon': lon,
        'p_radius_meters': radiusKm * 1000,
        'p_category_slugs': normalizedCategorySlugs.toList(),
        'p_feature_slugs': normalizedFeatureSlugs.toList(),
      },
    );

    return (response as List)
        .map<PointOfInterest>(
          (row) => PointOfInterest.fromSupabase(
            Map<String, dynamic>.from(row as Map),
          ),
        )
        .toList(growable: false);
  }

  Future<List<PoiFeatureNode>> loadFeaturesForPoi({
    required String poiId,
    required String languageCode,
    required String? countryCode,
  }) async {
    final normalizedPoiId = poiId.trim();

    if (normalizedPoiId.isEmpty) {
      return const <PoiFeatureNode>[];
    }

    final response = await supabase.rpc(
      'features_for_poi',
      params: {'p_poi_id': normalizedPoiId},
    );

    final rows = List<Map<String, dynamic>>.from(
      (response as List).map((row) => Map<String, dynamic>.from(row as Map)),
    );

    final nodes = rows
        .map((row) {
          final featureLabels = Map<String, dynamic>.from(
            row['labels'] as Map? ?? const {},
          );

          final sourceCategoryLabels = Map<String, dynamic>.from(
            row['source_category_labels'] as Map? ?? const {},
          );

          final featureLabel = _localizedValue(
            labels: featureLabels,
            languageCode: languageCode,
            countryCode: countryCode,
            fallback:
                row['name']?.toString().trim() ??
                row['slug']?.toString().trim() ??
                '',
          );

          final sourceCategoryLabel = _localizedValue(
            labels: sourceCategoryLabels,
            languageCode: languageCode,
            countryCode: countryCode,
            fallback:
                row['source_category_name']?.toString().trim() ??
                row['source_category_slug']?.toString().trim() ??
                '',
          );

          final slug = row['slug']?.toString().trim() ?? '';

          return PoiFeatureNode(
            id: row['id']?.toString() ?? '',
            slug: slug,
            label: featureLabel,
            definition: row['definition']?.toString().trim(),
            parentSlug: row['parent_slug']?.toString().trim(),
            rootFeatureSlug:
                row['root_feature_slug']?.toString().trim() ?? slug,
            sourceCategoryId:
                row['source_category_id']?.toString().trim() ?? '',
            sourceCategorySlug:
                row['source_category_slug']?.toString().trim() ?? '',
            sourceCategoryLabel: sourceCategoryLabel,
            sortOrder: (row['sort_order'] as num?)?.toInt() ?? 0,
            isSelected: row['is_selected'] == true,
            children: const [],
          );
        })
        .where((node) {
          return node.slug.isNotEmpty;
        })
        .toList(growable: false);

    return _buildPoiFeatureTree(nodes);
  }

  String _localizedValue({
    required Map<String, dynamic> labels,
    required String languageCode,
    required String? countryCode,
    required String fallback,
  }) {
    final normalizedLanguageCode = languageCode.trim().toLowerCase();

    final normalizedCountryCode = countryCode?.trim().toUpperCase();

    final localeKey =
        normalizedCountryCode == null || normalizedCountryCode.isEmpty
        ? normalizedLanguageCode
        : '$normalizedLanguageCode-$normalizedCountryCode';

    final languageFallbackKey = switch (normalizedLanguageCode) {
      'de' => 'de-DE',
      'fr' => 'fr-FR',
      'en' => 'en-US',
      _ => 'de-DE',
    };

    final candidates = <String?>[
      labels[localeKey]?.toString(),
      labels[languageFallbackKey]?.toString(),
      labels['de-DE']?.toString(),
      labels['de-CH']?.toString(),
      labels['en-US']?.toString(),
      labels['fr-FR']?.toString(),
      fallback,
    ];

    for (final candidate in candidates) {
      final normalizedCandidate = candidate?.trim();

      if (normalizedCandidate != null && normalizedCandidate.isNotEmpty) {
        return normalizedCandidate;
      }
    }

    return '';
  }

  List<PoiFeatureNode> _buildPoiFeatureTree(List<PoiFeatureNode> nodes) {
    final nodesByKey = <String, PoiFeatureNode>{};

    for (final node in nodes) {
      nodesByKey[_featureNodeKey(node)] = node;
    }

    final childrenByParentKey = <String, List<PoiFeatureNode>>{};

    final roots = <PoiFeatureNode>[];

    for (final node in nodes) {
      final parentSlug = node.parentSlug?.trim();

      if (parentSlug == null || parentSlug.isEmpty) {
        roots.add(node);
        continue;
      }

      final parentKey = _featureNodeKeyForValues(
        sourceCategorySlug: node.sourceCategorySlug,
        rootFeatureSlug: node.rootFeatureSlug,
        featureSlug: parentSlug,
      );

      if (!nodesByKey.containsKey(parentKey)) {
        roots.add(node);
        continue;
      }

      childrenByParentKey
          .putIfAbsent(parentKey, () => <PoiFeatureNode>[])
          .add(node);
    }

    PoiFeatureNode buildNode(PoiFeatureNode node) {
      final nodeKey = _featureNodeKey(node);

      final children = List<PoiFeatureNode>.from(
        childrenByParentKey[nodeKey] ?? const <PoiFeatureNode>[],
      );

      children.sort(_compareFeatureNodes);

      return node.copyWith(
        children: children.map(buildNode).toList(growable: false),
      );
    }

    roots.sort(_compareFeatureNodes);

    return roots.map(buildNode).toList(growable: false);
  }

  String _featureNodeKey(PoiFeatureNode node) {
    return _featureNodeKeyForValues(
      sourceCategorySlug: node.sourceCategorySlug,
      rootFeatureSlug: node.rootFeatureSlug,
      featureSlug: node.slug,
    );
  }

  String _featureNodeKeyForValues({
    required String sourceCategorySlug,
    required String rootFeatureSlug,
    required String featureSlug,
  }) {
    return '$sourceCategorySlug::$rootFeatureSlug::$featureSlug';
  }

  int _compareFeatureNodes(PoiFeatureNode first, PoiFeatureNode second) {
    final firstCategory = _normalizeSortLabel(first.sourceCategoryLabel);

    final secondCategory = _normalizeSortLabel(second.sourceCategoryLabel);

    final categoryComparison = firstCategory.compareTo(secondCategory);

    if (categoryComparison != 0) {
      return categoryComparison;
    }

    final firstLabel = _normalizeSortLabel(first.label);

    final secondLabel = _normalizeSortLabel(second.label);

    final labelComparison = firstLabel.compareTo(secondLabel);

    if (labelComparison != 0) {
      return labelComparison;
    }

    return first.slug.compareTo(second.slug);
  }

  String _normalizeSortLabel(String value) {
    return value
        .trim()
        .toLowerCase()
        .replaceAll('ä', 'ae')
        .replaceAll('ö', 'oe')
        .replaceAll('ü', 'ue')
        .replaceAll('ß', 'ss')
        .replaceAll('à', 'a')
        .replaceAll('á', 'a')
        .replaceAll('â', 'a')
        .replaceAll('ã', 'a')
        .replaceAll('å', 'a')
        .replaceAll('æ', 'ae')
        .replaceAll('ç', 'c')
        .replaceAll('è', 'e')
        .replaceAll('é', 'e')
        .replaceAll('ê', 'e')
        .replaceAll('ë', 'e')
        .replaceAll('ì', 'i')
        .replaceAll('í', 'i')
        .replaceAll('î', 'i')
        .replaceAll('ï', 'i')
        .replaceAll('ñ', 'n')
        .replaceAll('ò', 'o')
        .replaceAll('ó', 'o')
        .replaceAll('ô', 'o')
        .replaceAll('õ', 'o')
        .replaceAll('œ', 'oe')
        .replaceAll('ù', 'u')
        .replaceAll('ú', 'u')
        .replaceAll('û', 'u')
        .replaceAll('ÿ', 'y');
  }

  Future<String> submitFeatureChange({
    required String poiId,
    required Set<String> featureSlugs,
    String? reason,
  }) async {
    final normalizedPoiId = poiId.trim();

    if (normalizedPoiId.isEmpty) {
      throw ArgumentError.value(poiId, 'poiId');
    }

    final normalizedFeatureSlugs = featureSlugs
        .map((slug) => slug.trim())
        .where((slug) => slug.isNotEmpty)
        .toSet()
        .toList(growable: false);

    final response = await supabase.rpc(
      'submit_feature_change',
      params: {
        'p_poi_id': normalizedPoiId,
        'p_feature_slugs': normalizedFeatureSlugs,
        'p_reason': reason,
      },
    );

    return response as String;
  }

  Future<List<Map<String, dynamic>>> loadPendingFeatureChanges() async {
    final response = await supabase
        .from('change_requests')
        .select('''
        id,
        poi_id,
        change_type,
        old_data,
        new_data,
        changes,
        feature_revision,
        requested_by,
        requested_at,
        reason
      ''')
        .eq('change_type', 'feature_change')
        .eq('status', 'pending')
        .order('requested_at');

    return response
        .map((row) => Map<String, dynamic>.from(row))
        .toList(growable: false);
  }

  Future<Map<String, int>> loadPoiCountsByCategory({
    required double lat,
    required double lon,
    required double radiusKm,
    required Set<String> featureSlugs,
  }) async {
    final normalizedFeatureSlugs = featureSlugs
        .map((slug) => slug.trim())
        .where((slug) => slug.isNotEmpty)
        .toSet();

    final response = await supabase.rpc(
      'poi_counts_by_category',
      params: {
        'p_lat': lat,
        'p_lon': lon,
        'p_radius_meters': radiusKm * 1000,
        'p_feature_slugs': normalizedFeatureSlugs.toList(),
      },
    );

    if (response is! List) {
      throw const FormatException(
        'Die POI-Counts haben keine Liste zurückgegeben.',
      );
    }

    final rows = response
        .map<Map<String, dynamic>>(
          (row) => Map<String, dynamic>.from(row as Map),
        )
        .toList(growable: false);

    return <String, int>{
      for (final row in rows)
        row['category_slug'].toString():
            (row['poi_count'] as num?)?.toInt() ?? 0,
    };
  }

  Future<List<String>> loadCategorySlugsForPoi(String poiId) async {
    final response = await supabase
        .from('poi_categories_relations')
        .select('''
        categories(
          slug
        )
      ''')
        .eq('poi_id', poiId);

    final slugs = <String>{};

    for (final row in response) {
      final category = row['categories'];

      if (category is! Map) {
        continue;
      }

      final slug = category['slug']?.toString().trim();

      if (slug != null && slug.isNotEmpty) {
        slugs.add(slug);
      }
    }

    return slugs.toList(growable: false);
  }

  Future<String> submitCategoryChange({
    required String poiId,
    required List<String> categories,
    String? reason,
  }) async {
    final normalizedPoiId = poiId.trim();

    if (normalizedPoiId.isEmpty) {
      throw ArgumentError.value(poiId, 'poiId');
    }

    final normalizedCategories = categories
        .map((slug) => slug.trim())
        .where((slug) => slug.isNotEmpty)
        .toSet()
        .toList(growable: false);

    final response = await supabase.rpc(
      'submit_category_change',
      params: {
        'p_poi_id': normalizedPoiId,
        'p_category_slugs': normalizedCategories,
        'p_reason': reason,
      },
    );

    return response as String;
  }

  Future<String> reviewCategoryChange({
    required String requestId,
    required bool approve,
    String? comment,
  }) async {
    final normalizedRequestId = requestId.trim();

    if (normalizedRequestId.isEmpty) {
      throw ArgumentError.value(requestId, 'requestId');
    }

    final response = await supabase.rpc(
      'review_category_change',
      params: {
        'p_request_id': normalizedRequestId,
        'p_approve': approve,
        'p_comment': comment,
      },
    );

    return response as String;
  }

  Future<List<Map<String, dynamic>>> loadPendingCategoryChanges() async {
    final response = await supabase
        .from('change_requests')
        .select('''
        id,
        poi_id,
        change_type,
        old_data,
        new_data,
        requested_by,
        requested_at,
        reason
      ''')
        .eq('change_type', 'category_change')
        .eq('status', 'pending')
        .order('requested_at');

    return response
        .map((row) => Map<String, dynamic>.from(row))
        .toList(growable: false);
  }

  Future<String> submitLocationChange({
    required String poiId,
    required double lat,
    required double lon,
    required double expectedLat,
    required double expectedLon,
    String? reason,
  }) async {
    final normalizedPoiId = poiId.trim();

    if (normalizedPoiId.isEmpty) {
      throw ArgumentError.value(poiId, 'poiId');
    }

    if (!lat.isFinite || lat < -90 || lat > 90) {
      throw ArgumentError.value(lat, 'lat');
    }

    if (!lon.isFinite || lon < -180 || lon > 180) {
      throw ArgumentError.value(lon, 'lon');
    }

    if (!expectedLat.isFinite ||
        !expectedLon.isFinite ||
        expectedLat < -90 ||
        expectedLat > 90 ||
        expectedLon < -180 ||
        expectedLon > 180) {
      throw ArgumentError('Ungültige ursprüngliche Koordinaten.');
    }

    final response = await supabase.rpc(
      'submit_location_change',
      params: {
        'p_poi_id': normalizedPoiId,
        'p_lat': lat,
        'p_lon': lon,
        'p_expected_lat': expectedLat,
        'p_expected_lon': expectedLon,
        'p_reason': reason,
      },
    );

    return response as String;
  }

  Future<String> reviewLocationChange({
    required String requestId,
    required bool approve,
    String? comment,
  }) async {
    final normalizedRequestId = requestId.trim();

    if (normalizedRequestId.isEmpty) {
      throw ArgumentError.value(requestId, 'requestId');
    }

    final response = await supabase.rpc(
      'review_location_change',
      params: {
        'p_request_id': normalizedRequestId,
        'p_approve': approve,
        'p_comment': comment,
      },
    );

    return response as String;
  }

  Future<String> submitPoiAddition({
    required String name,
    required double lat,
    required double lon,
    required List<String> categories,
    String? reason,
  }) async {
    final normalizedName = name.trim();

    if (normalizedName.isEmpty) {
      throw ArgumentError.value(name, 'name');
    }

    if (!lat.isFinite || lat < -90 || lat > 90) {
      throw ArgumentError.value(lat, 'lat');
    }

    if (!lon.isFinite || lon < -180 || lon > 180) {
      throw ArgumentError.value(lon, 'lon');
    }

    final normalizedCategories = categories
        .map((slug) => slug.trim())
        .where((slug) => slug.isNotEmpty)
        .toSet()
        .toList(growable: false);

    final response = await supabase.rpc(
      'submit_poi_addition',
      params: {
        'p_name': normalizedName,
        'p_lat': lat,
        'p_lon': lon,
        'p_category_slugs': normalizedCategories,
        'p_reason': reason,
      },
    );

    return response as String;
  }

  Future<String> reviewPoiAddition({
    required String requestId,
    required bool approve,
    String? comment,
  }) async {
    final normalizedRequestId = requestId.trim();

    if (normalizedRequestId.isEmpty) {
      throw ArgumentError.value(requestId, 'requestId');
    }

    final response = await supabase.rpc(
      'review_poi_addition',
      params: {
        'p_request_id': normalizedRequestId,
        'p_approve': approve,
        'p_comment': comment,
      },
    );

    return response as String;
  }

  Future<String> submitPoiDeletion({
    required String poiId,
    String? reason,
  }) async {
    final normalizedPoiId = poiId.trim();

    if (normalizedPoiId.isEmpty) {
      throw ArgumentError.value(poiId, 'poiId');
    }

    final response = await supabase.rpc(
      'submit_poi_deletion',
      params: {'p_poi_id': normalizedPoiId, 'p_reason': reason},
    );

    return response as String;
  }

  Future<String> reviewPoiDeletion({
    required String requestId,
    required bool approve,
    String? comment,
  }) async {
    final normalizedRequestId = requestId.trim();

    if (normalizedRequestId.isEmpty) {
      throw ArgumentError.value(requestId, 'requestId');
    }

    final response = await supabase.rpc(
      'review_poi_deletion',
      params: {
        'p_request_id': normalizedRequestId,
        'p_approve': approve,
        'p_comment': comment,
      },
    );

    return response as String;
  }

  Future<String> submitPoiDataChange({
    required String poiId,
    required String field,
    required String operation,
    required String path,
    Map<String, dynamic>? value,
    String? reason,
  }) async {
    final normalizedPoiId = poiId.trim();
    final normalizedField = field.trim();
    final normalizedOperation = operation.trim();
    final normalizedPath = path.trim();

    if (normalizedPoiId.isEmpty) {
      throw ArgumentError.value(poiId, 'poiId');
    }

    if (!{'articles', 'images'}.contains(normalizedField)) {
      throw ArgumentError.value(field, 'field');
    }

    if (!{'add', 'remove'}.contains(normalizedOperation)) {
      throw ArgumentError.value(operation, 'operation');
    }

    if (normalizedPath.isEmpty) {
      throw ArgumentError.value(path, 'path');
    }

    if (normalizedOperation == 'add' &&
        (value == null || value['path'] != normalizedPath)) {
      throw ArgumentError.value(value, 'value');
    }

    final response = await supabase.rpc(
      'submit_poi_data_change',
      params: {
        'p_poi_id': normalizedPoiId,
        'p_field': normalizedField,
        'p_operation': normalizedOperation,
        'p_path': normalizedPath,
        'p_value': value,
        'p_reason': reason,
      },
    );

    return response as String;
  }

  Future<String> reviewPoiDataChange({
    required String requestId,
    required bool approve,
    String? comment,
  }) async {
    final normalizedRequestId = requestId.trim();

    if (normalizedRequestId.isEmpty) {
      throw ArgumentError.value(requestId, 'requestId');
    }

    final response = await supabase.rpc(
      'review_poi_data_change',
      params: {
        'p_request_id': normalizedRequestId,
        'p_approve': approve,
        'p_comment': comment,
      },
    );

    return response as String;
  }
}
