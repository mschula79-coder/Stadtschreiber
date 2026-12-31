import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:iconify_flutter/iconify_flutter.dart';
import 'package:iconify_flutter/icons/mdi.dart';
import 'package:stadtschreiber/models/bucket_list.dart';
import 'package:stadtschreiber/models/poi.dart';
import 'package:stadtschreiber/provider/app_state_provider.dart';
import 'package:stadtschreiber/provider/locale_provider.dart';
import 'package:stadtschreiber/provider/supabase_user_state_provider.dart';
import 'package:stadtschreiber/provider/user_bucket_list_provider.dart';
import 'package:stadtschreiber/provider/user_favorites_provider.dart';
import 'package:stadtschreiber/theme/app_layout.dart';
import 'package:stadtschreiber/utils/language_utils.dart';
import 'package:stadtschreiber/widgets/modal_poi_favorite_edit.dart';
import 'package:stadtschreiber/widgets/poi_bucket_mode_popup.dart';
import 'poi_panel_tabs.dart';
import '../provider/selected_poi_provider.dart';

class PoiPanel extends ConsumerStatefulWidget {
  final PointOfInterest selectedPoi;
  final VoidCallback onTogglePoiEditView;

  const PoiPanel({
    required this.selectedPoi,
    required this.onTogglePoiEditView,
    super.key,
  });

  @override
  ConsumerState<PoiPanel> createState() => _PoiPanelState();
}

class _PoiPanelState extends ConsumerState<PoiPanel> {
  double panelHeight = 460;
  bool _updatingBucketStatus = false;

  String _bucketIcon(BucketMode? mode) {
    return switch (mode) {
      null => Mdi.pail_outline,
      BucketMode.wannago => Mdi.bucket_plus_outline,
      BucketMode.wasthere => Mdi.pail,
      BucketMode.comeback => Mdi.bucket_plus,
    };
  }

  Future<void> _toggleBucketStatus() async {
    if (_updatingBucketStatus) {
      return;
    }

    setState(() {
      _updatingBucketStatus = true;
    });

    try {
      await ref
          .read(userBucketListProvider.notifier)
          .toggleBucketMode(widget.selectedPoi.id);
    } catch (error) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Bucket-Status konnte nicht geändert werden: $error'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _updatingBucketStatus = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final userState = ref.watch(supabaseUserStateProvider);

    final isLocalGuide = userState.isLocalGuide;
    final isUser = userState.isUser;

    final favorites = ref.watch(userFavoritesProvider).value ?? [];

    final isFavorite = favorites.any((f) => f.poiID == widget.selectedPoi.id);

    final bucketListAsync = ref.watch(userBucketListProvider);

    final bucketList = bucketListAsync.asData?.value;

    final bucketMode = bucketList?.getPoiStatus(widget.selectedPoi.id);

    final bucketLoading = bucketListAsync.isLoading || _updatingBucketStatus;

    final languageCode = ref.watch(localeProvider).languageCode;
    final countryCode = ref.watch(localeProvider).countryCode;

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
        boxShadow: [BoxShadow(blurRadius: 10, color: Colors.black26)],
      ),
      height: panelHeight,
      width: AppLayout.poiListPanelWidth(context),
      child: Column(
        children: [
          Container(
            height: 5,
            alignment: Alignment.center,
            margin: const EdgeInsets.only(top: 10, bottom: 0),
            child: Container(
              width: 50,
              height: 5,
              decoration: BoxDecoration(
                color: Colors.grey,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onVerticalDragUpdate: (details) {
              setState(() {
                panelHeight -= details.delta.dy;
                panelHeight = panelHeight.clamp(200.0, 800.0);
              });
            },
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                const SizedBox(width: 18),
                Expanded(
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          widget.selectedPoi.name,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 5),
                      if (isUser)
                        Builder(
                          builder: (buttonContext) {
                            return GestureDetector(
                              onLongPress:
                                  bucketLoading || bucketListAsync.hasError
                                  ? null
                                  : () => _showBucketModePopup(buttonContext),
                              child: IconButton(
                                visualDensity: VisualDensity.compact,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                                tooltip: bucketLoading
                                    ? 'loading'
                                    : getText(
                                        bucketMode?.name ?? 'bucketNotInterested',
                                        languageCode: languageCode,
                                        countryCode: countryCode,
                                      ),
                                onPressed:
                                    bucketLoading || bucketListAsync.hasError
                                    ? null
                                    : _toggleBucketStatus,
                                icon: bucketLoading
                                    ? const SizedBox(
                                        width: 24,
                                        height: 24,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : Iconify(
                                        _bucketIcon(bucketMode),
                                        color: bucketMode == null
                                            ? Colors.grey.shade400
                                            : Colors.amber,
                                        size: 24,
                                      ),
                              ),
                            );
                          },
                        ),
                      const SizedBox(width: 5),
                      isUser
                          ? isFavorite
                                ? IconButton(
                                    visualDensity: VisualDensity.compact,
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(),
                                    icon: Iconify(
                                      Mdi.bookmark,
                                      color: Colors.black87,
                                      size: 24,
                                    ),
                                    onPressed: () {
                                      showDialog(
                                        context: context,
                                        builder: (_) => PoiFavoriteEditModal(
                                          pois: [widget.selectedPoi],
                                        ),
                                      );
                                    },
                                  )
                                : IconButton(
                                    visualDensity: VisualDensity.compact,
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(),
                                    icon: Iconify(
                                      Mdi.bookmark_outline,
                                      color: Colors.grey.shade400,
                                    ),
                                    onPressed: () {
                                      showDialog(
                                        context: context,
                                        builder: (_) => PoiFavoriteEditModal(
                                          pois: [widget.selectedPoi],
                                        ),
                                      );
                                    },
                                  )
                          : const SizedBox.shrink(),
                      const SizedBox(width: 5),
                      isLocalGuide
                          ? Padding(
                              padding: const EdgeInsets.only(left: 0, right: 5),
                              child: IconButton(
                                visualDensity: VisualDensity.compact,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                                onPressed: widget.onTogglePoiEditView,
                                icon: !ref.watch(appStateProvider).isPoiEditMode
                                    ? const Icon(
                                        Icons.edit,
                                        color: Color.fromARGB(255, 42, 23, 86),
                                      )
                                    : const Icon(
                                        Icons.edit_off,
                                        color: Color.fromARGB(255, 42, 23, 86),
                                      ),
                              ),
                            )
                          : const SizedBox.shrink(),
                    ],
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  icon: const Icon(Icons.close),
                  onPressed: () {
                    ref.read(selectedPoiProvider.notifier).clear();
                    ref.read(appStateProvider.notifier).setPoiEditMode(false);
                    ref
                        .read(appStateProvider.notifier)
                        .setPoiGeomEditMode(false);
                  },
                ),
                const SizedBox(width: 8),
              ],
            ),
          ),
          Expanded(child: PoiPanelTabs()),
        ],
      ),
    );
  }

  Future<void> _showBucketModePopup(BuildContext buttonContext) async {
    if (_updatingBucketStatus) return;

    final selection = await PoiBucketModePopup.show(buttonContext);

    if (selection == null || !mounted) return;

    setState(() {
      _updatingBucketStatus = true;
    });

    try {
      await ref
          .read(userBucketListProvider.notifier)
          .setBucketMode(widget.selectedPoi.id, selection.bucketMode);
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      if (mounted) {
        setState(() {
          _updatingBucketStatus = false;
        });
      }
    }
  }
}
