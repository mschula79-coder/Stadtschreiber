import 'package:stadtschreiber/models/poi.dart';

enum BucketMode { wannago, wasthere, comeback }

class BucketList {
  final List<PointOfInterest> pois;
  final Map<String, BucketMode?> poiBucketStatuses;

  const BucketList({
    required this.pois,
    required this.poiBucketStatuses,
  });

  bool containsPoi(String poiId) {
    return poiBucketStatuses.containsKey(poiId);
  }

  BucketMode? getPoiStatus(String poiId) {
    return poiBucketStatuses[poiId];
  }
}