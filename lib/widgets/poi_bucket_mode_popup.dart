import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:iconify_flutter/iconify_flutter.dart';
import 'package:iconify_flutter/icons/mdi.dart';
import 'package:stadtschreiber/models/bucket_list.dart';
import 'package:stadtschreiber/provider/locale_provider.dart';
import 'package:stadtschreiber/utils/language_utils.dart';

enum BucketModeSelection {
  wannago,
  wasthere,
  comeback,
  remove;

  BucketMode? get bucketMode {
    return switch (this) {
      BucketModeSelection.wannago => BucketMode.wannago,
      BucketModeSelection.wasthere => BucketMode.wasthere,
      BucketModeSelection.comeback => BucketMode.comeback,
      BucketModeSelection.remove => null,
    };
  }
}

class PoiBucketModePopup extends ConsumerWidget {
  final ValueChanged<BucketModeSelection> onSelected;
  final bool enabled;

  const PoiBucketModePopup({
    super.key,
    required this.onSelected,
    this.enabled = true,
  });

  static List<PopupMenuEntry<BucketModeSelection>> _buildItems(
    String languageCode,
    String? countryCode,
  ) {
    return [
      PopupMenuItem(
        value: BucketModeSelection.wannago,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Iconify(Mdi.bucket_plus_outline, size: 22),
            const SizedBox(width: 12),
            Text(
              getText(
                'wannago',
                languageCode: languageCode,
                countryCode: countryCode,
              ),
            ),
          ],
        ),
      ),
      PopupMenuItem(
        value: BucketModeSelection.wasthere,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Iconify(Mdi.pail, size: 22),
            const SizedBox(width: 12),
            Text(
              getText(
                'wasthere',
                languageCode: languageCode,
                countryCode: countryCode,
              ),
            ),
          ],
        ),
      ),
      PopupMenuItem(
        value: BucketModeSelection.comeback,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Iconify(Mdi.bucket_plus, size: 22),
            const SizedBox(width: 12),
            Text(
              getText(
                'comeback',
                languageCode: languageCode,
                countryCode: countryCode,
              ),
            ),
          ],
        ),
      ),
      PopupMenuItem(
        value: BucketModeSelection.remove,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Iconify(Mdi.pail_minus_outline, size: 22),
            const SizedBox(width: 12),
            Text(
              getText(
                'bucketNotInterested',
                languageCode: languageCode,
                countryCode: countryCode,
              ),
            ),
          ],
        ),
      ),
    ];
  }

  static Future<BucketModeSelection?> show(BuildContext context) async {
    final locale = ProviderScope.containerOf(context).read(localeProvider);

    final renderObject = context.findRenderObject();

    if (renderObject is! RenderBox || !renderObject.hasSize) {
      return null;
    }

    final overlay = Overlay.of(context).context.findRenderObject();

    if (overlay is! RenderBox || !overlay.hasSize) {
      return null;
    }

    final offset = renderObject.localToGlobal(Offset.zero, ancestor: overlay);

    final rect = offset & renderObject.size;

    const menuHeight = 208.0;

    final spaceAbove = rect.top;
    final spaceBelow = overlay.size.height - rect.bottom;

    final showAbove = spaceAbove >= menuHeight || spaceAbove > spaceBelow;

    final top = showAbove
        ? (rect.top - menuHeight).clamp(0.0, overlay.size.height - menuHeight)
        : rect.bottom;

    final position = RelativeRect.fromLTRB(
      rect.left,
      top,
      overlay.size.width - rect.right,
      overlay.size.height - top,
    );

    return showMenu<BucketModeSelection>(
      context: context,
      position: position,
      items: _buildItems(locale.languageCode, locale.countryCode),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(localeProvider);

    return PopupMenuButton<BucketModeSelection>(
      enabled: enabled,
      padding: EdgeInsets.zero,
      position: PopupMenuPosition.over,
      tooltip: getText(
        'bucketList',
        languageCode: locale.languageCode,
        countryCode: locale.countryCode,
      ),
      onSelected: onSelected,
      itemBuilder: (context) =>
          _buildItems(locale.languageCode, locale.countryCode),
      child: enabled
          ? const Iconify(
              Mdi.pail_plus_outline,
              color: Colors.black87,
              size: 24,
            )
          : const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
    );
  }
}
