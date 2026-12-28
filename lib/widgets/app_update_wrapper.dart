import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:upgrader/upgrader.dart';

class AppUpdateWrapper extends StatelessWidget {
  final Widget child;

  const AppUpdateWrapper({
    super.key,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    if (kIsWeb) {
      return child;
    }

    final platform = defaultTargetPlatform;

    if (platform != TargetPlatform.android &&
        platform != TargetPlatform.iOS) {
      return child;
    }

    return UpgradeAlert(
      dialogStyle: platform == TargetPlatform.iOS
          ? UpgradeDialogStyle.cupertino
          : UpgradeDialogStyle.material,
      showIgnore: false,
      showLater: true,
      showReleaseNotes: true,
      child: child,
    );
  }
}