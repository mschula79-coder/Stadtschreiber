import 'package:stadtschreiber/models/bucket_list.dart';
import 'package:stadtschreiber/models/poi.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class BucketListRepository {
  final SupabaseClient supabase;

  BucketListRepository(this.supabase);

  Future<String?> _getBucketListId(String userId) async {
    final response = await supabase
        .from('favorite_lists')
        .select('id')
        .eq('user_id', userId)
        .eq('list_type', 'bucket_list')
        .maybeSingle();

    return response?['id'] as String?;
  }

  Future<BucketList?> fetchBucketList(String userId) async {
    final normalizedUserId = userId.trim();

    if (normalizedUserId.isEmpty) {
      return null;
    }

    final bucketListId = await _getBucketListId(normalizedUserId);

    if (bucketListId == null) {
      return null;
    }

    final bucketPoiData = await supabase
        .from('favorites')
        .select('poi_id, bucketstatus')
        .eq('list_id', bucketListId);

    if (bucketPoiData.isEmpty) {
      return const BucketList(
        pois: <PointOfInterest>[],
        poiBucketStatuses: <String, BucketMode?>{},
      );
    }

    final poiBucketStatuses = <String, BucketMode?>{};

    for (final row in bucketPoiData) {
      final poiId = row['poi_id'] as String;
      final status = row['bucketstatus'] as String?;

      poiBucketStatuses[poiId] = status == null
          ? null
          : BucketMode.values.byName(status);
    }

    final poiIds = poiBucketStatuses.keys.toList();

    final poiData = await supabase
        .from('pois')
        .select('*')
        .inFilter('id', poiIds)
        .order('name');

    final pois = poiData
        .map((row) => PointOfInterest.fromSupabase(row))
        .toList();

    return BucketList(pois: pois, poiBucketStatuses: poiBucketStatuses);
  }

  Future<void> setBucketMode({
    required String userId,
    required String poiId,
    required BucketMode? mode,
  }) async {
    final normalizedUserId = userId.trim();

    if (normalizedUserId.isEmpty) {
      throw StateError('Kein Benutzer angemeldet.');
    }

    if (supabase.auth.currentUser?.id != normalizedUserId) {
      throw StateError('Die Benutzersitzung ist nicht mehr gültig.');
    }

    final bucketListId = await _getBucketListId(normalizedUserId);

    if (bucketListId == null) {
      throw StateError('Bucket List nicht gefunden.');
    }

    final favoriteData = await supabase
        .from('favorites')
        .select('id')
        .eq('list_id', bucketListId)
        .eq('poi_id', poiId)
        .maybeSingle();

    final favoriteId = favoriteData?['id'];

    if (mode == null) {
      if (favoriteId != null) {
        await supabase
            .from('favorites')
            .delete()
            .eq('id', favoriteId)
            .eq('list_id', bucketListId);
      }

      return;
    }

    if (favoriteId == null) {
      await supabase.from('favorites').insert({
        'list_id': bucketListId,
        'poi_id': poiId,
        'bucketstatus': mode.name,
      });

      return;
    }

    await supabase
        .from('favorites')
        .update({'bucketstatus': mode.name})
        .eq('id', favoriteId)
        .eq('list_id', bucketListId);
  }
}
