import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:stadtschreiber/models/bucket_list_category_node.dart';
import 'package:stadtschreiber/models/category_node_localized.dart';
import 'package:stadtschreiber/models/poi.dart';
import 'package:stadtschreiber/provider/categories_localized_provider.dart';
import 'package:stadtschreiber/provider/user_bucket_list_provider.dart';

final userBucketListTreeProvider = FutureProvider<List<BucketListCategoryNode>>(
  (ref) async {
    final bucketList = await ref.watch(userBucketListProvider.future);

    if (bucketList == null || bucketList.pois.isEmpty) {
      return <BucketListCategoryNode>[];
    }

    final categories = ref.watch(localizedCategoriesProvider);

    final poisByCategorySlug = <String, List<PointOfInterest>>{};

    for (final poi in bucketList.pois) {
      for (final slug in (poi.categories ?? <String>[]).toSet()) {
        poisByCategorySlug
            .putIfAbsent(slug, () => <PointOfInterest>[])
            .add(poi);
      }
    }

    BucketListCategoryNode? buildNode(LocalizedCategoryNode category) {
      final children = <BucketListCategoryNode>[];

      for (final child in category.children) {
        final childNode = buildNode(child);

        if (childNode != null) {
          children.add(childNode);
        }
      }

      final pois = poisByCategorySlug[category.slug] ?? <PointOfInterest>[];

      if (pois.isEmpty && children.isEmpty) {
        return null;
      }

      return BucketListCategoryNode(
        category: category,
        children: children,
        pois: pois,
      );
    }

    final result = <BucketListCategoryNode>[];

    for (final category in categories) {
      final node = buildNode(category);

      if (node != null) {
        result.add(node);
      }
    }

    return result;
  },
);
