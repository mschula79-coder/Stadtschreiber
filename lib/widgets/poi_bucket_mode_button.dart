import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:stadtschreiber/provider/locale_provider.dart';
import 'package:stadtschreiber/provider/user_bucket_list_provider.dart';
import 'package:stadtschreiber/utils/language_utils.dart';
import 'package:stadtschreiber/widgets/poi_bucket_mode_popup.dart';

class PoiBucketModeButton extends ConsumerStatefulWidget {
  const PoiBucketModeButton({super.key});

  @override
  ConsumerState<PoiBucketModeButton> createState() =>
      _PoiBucketModeButtonState();
}

class _PoiBucketModeButtonState extends ConsumerState<PoiBucketModeButton> {
  bool _isUpdating = false;

  Future<void> _setBucketMode(BucketModeSelection selection) async {
    if (_isUpdating) return;

    final locale = ref.read(localeProvider);
    final languageCode = locale.languageCode;
    final countryCode = locale.countryCode;

    setState(() {
      _isUpdating = true;
    });

    try {
      await ref
          .read(userBucketListProvider.notifier)
          .toggleBucketModeForSelectedPois(selection.bucketMode);
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${getText('bucketStatusUpdateFailed', languageCode: languageCode, countryCode: countryCode)}: $error',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isUpdating = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PoiBucketModePopup(
      enabled: !_isUpdating,
      onSelected: _setBucketMode,
    );
  }
}