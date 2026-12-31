import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:iconify_flutter/iconify_flutter.dart';
import 'package:iconify_flutter/icons/mdi.dart';
import 'package:stadtschreiber/models/bucket_list_category_node.dart';
import 'package:stadtschreiber/models/poi.dart';
import 'package:stadtschreiber/models/poi_selection_modes.dart';
import 'package:stadtschreiber/provider/locale_provider.dart';
import 'package:stadtschreiber/provider/user_bucket_list_provider.dart';
import 'package:stadtschreiber/provider/user_bucket_list_tree_provider.dart';
import 'package:stadtschreiber/provider/visible_pois_menu_state_provider.dart';
import 'package:stadtschreiber/utils/category_localization_utils.dart';
import 'package:stadtschreiber/utils/language_utils.dart';
import 'package:stadtschreiber/widgets/_icon_getter.dart';
import 'package:stadtschreiber/widgets/poi_list_item.dart';

class PoiBucketListSelection extends ConsumerStatefulWidget {
  final ValueChanged<PointOfInterest> onPoiTap;
  final VoidCallback onClose;

  const PoiBucketListSelection({
    super.key,
    required this.onPoiTap,
    required this.onClose,
  });

  @override
  ConsumerState<PoiBucketListSelection> createState() {
    return _PoiBucketListSelectionState();
  }
}

class _PoiBucketListSelectionState
    extends ConsumerState<PoiBucketListSelection> {
  final TextEditingController _filterController = TextEditingController();
  final ExpansibleController expansionController = ExpansibleController();

  final Set<String> _hiddenSubcategoryIds = <String>{};

  PoiSelectionMode? _lastMode;

  String _filter = '';

  bool isFilterActive = false;
  bool expandAll = false;

  @override
  void dispose() {
    _filterController.dispose();
    expansionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final locale = ref.watch(localeProvider);
    final languageCode = locale.languageCode;
    final countryCode = locale.countryCode;

    final mode = ref.watch(visiblePoisMenuStateProvider).poiSelectionMode;

    final bucketListAsync = ref.watch(userBucketListProvider);
    final bucketTreeAsync = ref.watch(userBucketListTreeProvider);

    final bucketList = bucketListAsync.asData?.value;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _lastMode == mode) {
        return;
      }

      if (mode == PoiSelectionMode.bucketlists) {
        expansionController.expand();
      }

      _lastMode = mode;
    });

    return Theme(
      data: Theme.of(context).copyWith(
        dividerColor: Colors.transparent,
        dividerTheme: const DividerThemeData(
          color: Colors.transparent,
          space: 0,
          thickness: 0,
        ),
        listTileTheme: const ListTileThemeData(contentPadding: EdgeInsets.zero),
      ),
      child: ListTileTheme(
        contentPadding: EdgeInsets.zero,
        horizontalTitleGap: 0,
        minLeadingWidth: 0,
        minVerticalPadding: 0,
        child: ExpansionTile(
          key: const ValueKey('bucket_list_tile'),
          controller: expansionController,
          tilePadding: const EdgeInsets.only(left: 0, right: 15),
          childrenPadding: EdgeInsets.zero,
          visualDensity: VisualDensity.compact,
          initiallyExpanded: false,
          collapsedShape: const Border(),
          shape: const Border(),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          expandedAlignment: Alignment.topLeft,
          onExpansionChanged: (expanded) {
            ref
                .read(visiblePoisMenuStateProvider.notifier)
                .setTileExpanded('bucket_list_tile', expanded);

            if (expanded) {
              ref
                  .read(visiblePoisMenuStateProvider.notifier)
                  .setPoiSelectionMode(PoiSelectionMode.bucketlists);
            }
          },
          title: Row(
            children: [
              Iconify(Mdi.pail, color: Colors.grey.shade600),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  getText(
                    'bucketList',
                    languageCode: languageCode,
                    countryCode: countryCode,
                  ),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              
            ],
          ),
          children: [
            const SizedBox(height: 8),
            _buildFilterField(
              languageCode: languageCode,
              countryCode: countryCode,
            ),
            const SizedBox(height: 8),
            bucketTreeAsync.when(
              data: (tree) {
                if (bucketList == null || bucketList.pois.isEmpty) {
                  return _buildEmptyState(
                    languageCode: languageCode,
                    countryCode: countryCode,
                  );
                }

                final filteredTree = _filterCategoryTree(tree, _filter);

                if (filteredTree.isEmpty) {
                  return _buildEmptyState(
                    languageCode: languageCode,
                    countryCode: countryCode,
                  );
                }

                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ...filteredTree.map(
                      (node) => _buildCategoryNode(
                        context,
                        node,
                        depth: 0,
                        languageCode: languageCode,
                        countryCode: countryCode,
                      ),
                    ),
                  ],
                );
              },
              loading: () {
                return const Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                );
              },
              error: (error, stackTrace) {
                return Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Icon(
                        Icons.error_outline,
                        color: Theme.of(context).colorScheme.error,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          error.toString(),
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterField({
    required String languageCode,
    required String? countryCode,
  }) {
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 0, 4, 0),
      margin: const EdgeInsets.fromLTRB(4, 2, 4, 4),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(8),
        boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 6)],
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _filterController,
              decoration: InputDecoration(
                hintText: getText(
                  'filterCategories',
                  languageCode: languageCode,
                  countryCode: countryCode,
                ),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.fromLTRB(0, 8, 0, 8),
                isDense: true,
              ),
              onChanged: (value) {
                if (!mounted) return;

                setState(() {
                  _filter = CategoryLocalizationUtils.normalizeLabel(value);
                  expandAll = _filter.isNotEmpty;
                });
              },
            ),
          ),
          IconButton(
            onPressed: () {
              setState(() {
                if (isFilterActive) {
                  _filter = '';
                  _filterController.clear();
                  expandAll = false;
                }

                isFilterActive = !isFilterActive;
              });
            },
            icon: Icon(
              isFilterActive ? Icons.filter_alt_off : Icons.filter_alt,
            ),
          ),
        ],
      ),
    );
  }

  List<BucketListCategoryNode> _filterCategoryTree(
    List<BucketListCategoryNode> nodes,
    String filter,
  ) {
    if (filter.isEmpty) {
      return nodes;
    }

    final result = <BucketListCategoryNode>[];

    for (final node in nodes) {
      final normalizedLabel = CategoryLocalizationUtils.normalizeLabel(
        node.category.label,
      );

      final categoryMatches = normalizedLabel.contains(filter);

      final matchingPois = node.pois.where((poi) {
        final normalizedName = CategoryLocalizationUtils.normalizeLabel(
          poi.name,
        );

        return normalizedName.contains(filter);
      }).toList();

      final filteredChildren = _filterCategoryTree(node.children, filter);

      if (categoryMatches) {
        result.add(node);
        continue;
      }

      if (matchingPois.isNotEmpty || filteredChildren.isNotEmpty) {
        result.add(
          BucketListCategoryNode(
            category: node.category,
            children: filteredChildren,
            pois: matchingPois,
          ),
        );
      }
    }

    return result;
  }

  List<PointOfInterest> _collectPois(BucketListCategoryNode node) {
    final poisById = <String, PointOfInterest>{};

    void collect(BucketListCategoryNode current) {
      for (final poi in current.pois) {
        poisById.putIfAbsent(poi.id, () => poi);
      }

      for (final child in current.children) {
        collect(child);
      }
    }

    collect(node);

    final pois = poisById.values.toList();

    pois.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

    return pois;
  }

  Widget _buildSubcategoryButton(
    BucketListCategoryNode node, {
    required double leftPadding,
    required String languageCode,
    required String? countryCode,
  }) {
    final isHidden = _hiddenSubcategoryIds.contains(node.category.id);

    return Padding(
      padding: EdgeInsets.only(left: leftPadding + 32, right: 15, bottom: 8),
      child: Align(
        alignment: Alignment.centerLeft,
        child: TextButton(
          style: TextButton.styleFrom(
            padding: EdgeInsets.zero,
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            alignment: Alignment.centerLeft,
          ),
          onPressed: () {
            setState(() {
              if (isHidden) {
                _hiddenSubcategoryIds.remove(node.category.id);
              } else {
                _hiddenSubcategoryIds.add(node.category.id);
              }
            });
          },
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              isHidden 
              ? Iconify(Mdi.file_tree, size: 16, color: Theme.of(context).colorScheme.primary) 
              : Iconify(Mdi.file_tree_outline, size: 16, color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  getText(
                    isHidden ? 'showSubcategories' : 'hideSubcategories',
                    languageCode: languageCode,
                    countryCode: countryCode,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryNode(
    BuildContext context,
    BucketListCategoryNode node, {
    required int depth,
    required String languageCode,
    required String? countryCode,
  }) {
    final category = node.category;
    final categorySlug = category.slug.trim();

    if (categorySlug.isEmpty) {
      return const SizedBox.shrink();
    }

    final leftPadding = depth * 16.0;

    final isRoot = depth == 0;
    final hasSubcategories = node.children.isNotEmpty;

    final hideSubcategories =
        isRoot && _hiddenSubcategoryIds.contains(category.id);

    final poiCount = _countPois(node);

    final displayedPois = hideSubcategories ? _collectPois(node) : node.pois;

    Widget buildTitle() {
      return Wrap(
        spacing: 6,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(category.label, style: const TextStyle(fontSize: 16)),
          if (isRoot) getIcon(categorySlug, 28, null),
          Text('($poiCount)', style: Theme.of(context).textTheme.labelSmall),
        ],
      );
    }

    if (hasSubcategories || node.pois.isNotEmpty) {
      return ExpansionTile(
        key: PageStorageKey<String>(
          'bucket-category-${category.id}-${expandAll ? 'expanded' : 'collapsed'}',
        ),
        tilePadding: EdgeInsets.only(left: leftPadding, right: 15),
        childrenPadding: EdgeInsets.zero,
        visualDensity: VisualDensity.compact,
        initiallyExpanded: expandAll,
        controlAffinity: ListTileControlAffinity.trailing,
        collapsedShape: const Border(),
        shape: const Border(),
        title: buildTitle(),
        children: [
          if (isRoot && hasSubcategories)
            _buildSubcategoryButton(
              node,
              leftPadding: leftPadding,
              languageCode: languageCode,
              countryCode: countryCode,
            ),
          ...displayedPois.map(
            (poi) => _buildPoiTile(context, poi, depth: depth + 1),
          ),
          if (!hideSubcategories)
            ...node.children.map(
              (child) => _buildCategoryNode(
                context,
                child,
                depth: depth + 1,
                languageCode: languageCode,
                countryCode: countryCode,
              ),
            ),
        ],
      );
    }

    return const SizedBox.shrink();
  }

  Widget _buildPoiTile(
    BuildContext context,
    PointOfInterest poi, {
    required int depth,
  }) {
    final bucketList = ref.watch(userBucketListProvider).asData?.value;
    final bucketMode = bucketList?.getPoiStatus(poi.id);

    return Padding(
      padding: EdgeInsets.only(left: depth * 16.0),
      child: PoiListItem(
        poi: poi,
        bucketMode: bucketMode,
        showBucketMode: true,
        selectEnabled: true,
        imageWidth: 80,
        imageHeight: 80,
        paddingLeft: 0,
        onTap: () {
          widget.onPoiTap(poi);
        },
      ),
    );
  }

  int _countPois(BucketListCategoryNode node) {
    final poiIds = <String>{};

    void collect(BucketListCategoryNode current) {
      for (final poi in current.pois) {
        poiIds.add(poi.id);
      }

      for (final child in current.children) {
        collect(child);
      }
    }

    collect(node);

    return poiIds.length;
  }

  Widget _buildEmptyState({
    required String languageCode,
    required String? countryCode,
  }) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: Text(
          getText(
            'noPoisOnBucketList',
            languageCode: languageCode,
            countryCode: countryCode,
          ),
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ),
    );
  }
}
