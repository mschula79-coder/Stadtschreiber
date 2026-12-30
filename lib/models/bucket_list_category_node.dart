import 'package:stadtschreiber/models/category_node_localized.dart';
import 'package:stadtschreiber/models/poi.dart';

class BucketListCategoryNode {
  final LocalizedCategoryNode category;
  final List<BucketListCategoryNode> children;
  final List<PointOfInterest> pois;

  const BucketListCategoryNode({
    required this.category,
    required this.children,
    required this.pois,
  });
}