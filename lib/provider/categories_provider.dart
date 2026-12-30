import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:stadtschreiber/models/category.dart';
import 'package:stadtschreiber/models/category_dto.dart';
import 'package:stadtschreiber/models/rating_criterion.dart';
import 'package:stadtschreiber/provider/category_repository_provider.dart';
import 'package:stadtschreiber/state/categories_state.dart';

final categoriesProvider =
    NotifierProvider<CategoriesNotifier, CategoriesStateData>(
      CategoriesNotifier.new,
      name: 'categoriesProvider',
    );

class CategoriesNotifier extends Notifier<CategoriesStateData> {
  @override
  CategoriesStateData build() {
    return CategoriesStateData.initial;
  }

  Future<void> loadCategoryTree() async {
    final repo = ref.read(categoriesRepositoryProvider);

    final list = await repo.loadCategoryTree();

    final slugToId = <String, String>{};

    void collect(CategoryNode node) {
      slugToId[node.slug] = node.id;

      for (final child in node.children) {
        collect(child);
      }
    }

    for (final root in list) {
      collect(root);
    }

    state = state.copyWith(categories: list, slugToId: slugToId);
  }
}

final categoryIdBySlugProvider = Provider.family<String?, String>((ref, slug) {
  return ref.watch(categoriesProvider.select((state) => state.slugToId[slug]));
});

final criteriaForCategoryProvider =
    FutureProvider.family<List<RatingCriterionDTO>, String>((
      ref,
      categoryId,
    ) async {
      final repository = ref.read(categoriesRepositoryProvider);

      return repository.criteriaForCategory(categoryId);
    });

final categorySlugsForCriterionProvider =
    FutureProvider.family<List<String>, String>((ref, criterionId) {
      final repository = ref.read(categoriesRepositoryProvider);

      return repository.categorySlugsForCriterion(criterionId);
    });

final categoriesListProvider = FutureProvider<List<CategoryDto>>((ref) {
  final repository = ref.read(categoriesRepositoryProvider);

  return repository.categoriesList();
});

final childrenProvider = FutureProvider.family<List<CategoryDto>, String>((
  ref,
  parentId,
) {
  final repository = ref.read(categoriesRepositoryProvider);

  return repository.childrenForParentId(parentId);
});

final globalCriteriaProvider = FutureProvider<List<RatingCriterionDTO>>((ref) {
  final repository = ref.read(categoriesRepositoryProvider);

  return repository.criteriaListGlobal();
});

typedef CategoryCriteriaEntry = ({
  String categoryId,
  String categorySlug,
  List<RatingCriterionDTO> criteria,
});

final categoryCriteriaForSlugsProvider = FutureProvider.autoDispose
    .family<List<CategoryCriteriaEntry>, String>((ref, categorySlugsKey) async {
      final categorySlugs = categorySlugsKey
          .split('\u001f')
          .map((slug) => slug.trim())
          .where((slug) => slug.isNotEmpty)
          .toSet();

      if (categorySlugs.isEmpty) {
        return const <CategoryCriteriaEntry>[];
      }

      final categoryPaths = ref.watch(categoryPathsBySlugProvider);

      final uniqueCategoriesById = <String, CategoryNode>{};

      for (final categorySlug in categorySlugs) {
        final categoryPath = categoryPaths[categorySlug];

        if (categoryPath == null) {
          continue;
        }

        for (final category in categoryPath) {
          uniqueCategoriesById.putIfAbsent(category.id, () => category);
        }
      }

      if (uniqueCategoriesById.isEmpty) {
        return const <CategoryCriteriaEntry>[];
      }

      final entries = await Future.wait(
        uniqueCategoriesById.values.map((category) async {
          final criteria = await ref.watch(
            criteriaForCategoryProvider(category.id).future,
          );

          return (
            categoryId: category.id,
            categorySlug: category.slug,
            criteria: criteria,
          );
        }),
      );

      return entries
          .where((entry) => entry.criteria.isNotEmpty)
          .map(
            (entry) => (
              categoryId: entry.categoryId,
              categorySlug: entry.categorySlug,
              criteria: List<RatingCriterionDTO>.unmodifiable(entry.criteria),
            ),
          )
          .toList(growable: false);
    });

final categoryPathsBySlugProvider = Provider<Map<String, List<CategoryNode>>>((
  ref,
) {
  final categories = ref.watch(
    categoriesProvider.select((state) => state.categories),
  );

  final paths = <String, List<CategoryNode>>{};

  void collect(CategoryNode node, List<CategoryNode> parentPath) {
    final path = <CategoryNode>[...parentPath, node];

    paths[node.slug] = path;

    for (final child in node.children) {
      collect(child, path);
    }
  }

  for (final root in categories) {
    collect(root, const <CategoryNode>[]);
  }

  return paths;
});
