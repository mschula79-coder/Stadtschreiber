import 'package:flutter/material.dart';
import 'package:iconify_flutter/icons/mdi.dart';
import 'package:iconify_flutter/iconify_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:stadtschreiber/provider/app_state_provider.dart';
import 'package:stadtschreiber/provider/supabase_user_state_provider.dart';
import 'package:stadtschreiber/widgets/user_actions_bar.dart';

class MapActions extends ConsumerStatefulWidget {
  final VoidCallback onChangeStyle;
  final VoidCallback onLocateMe;
  final VoidCallback onRemoveThumbnails;
  final VoidCallback onAddPoi;
  final bool isAdmin;
  final bool isEditor;
  final bool isAdminViewEnabled;

  const MapActions({
    super.key,
    required this.onChangeStyle,
    required this.onLocateMe,
    required this.onAddPoi,
    required this.onRemoveThumbnails,
    required this.isAdmin,
    required this.isEditor,
    required this.isAdminViewEnabled,
  });

  @override
  ConsumerState<MapActions> createState() => _MapActionsState();
}

class _MapActionsState extends ConsumerState<MapActions> {
  bool userActionsExpanded = false;

  @override
  Widget build(BuildContext context) {

    return Stack(
      children: [
        // MAP ACTIONS BUTTONS
        if (userActionsExpanded)
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                setState(() {
                  userActionsExpanded = false;
                });
              },

              child: Container(color: Colors.transparent),
            ),
          ),

        Positioned(
          bottom: 50,
          right: 20,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: 6,
            children: [
              // Goto current location
              FloatingActionButton(
                heroTag: "locateMe",
                onPressed: () {
                  widget.onLocateMe();
                },
                mini: true,
                child: const Icon(Icons.my_location),
              ),

              const SizedBox(height: 0),

              // Poi List
              FloatingActionButton(
                heroTag: "showList",
                onPressed: () {
                  ref.read(appStateProvider.notifier).setPoiListVisible(true);
                },
                mini: true,
                child: Icon(Icons.list_rounded),
              ),

              const SizedBox(height: 0),

              //Clear thumbnails
              FloatingActionButton(
                heroTag: "removeThumbnails",
                onPressed: () {
                  widget.onRemoveThumbnails();
                },
                mini: true,

                child:  Iconify(Mdi.visibility_off_outline, size: 24, color: Theme.of(context).colorScheme.onPrimaryContainer),
              ),
              const SizedBox(height: 0),

              // Goto current location
              if (ref.read(supabaseUserStateProvider).isEditor)
                FloatingActionButton(
                  heroTag: "addPoi",
                  onPressed: widget.onAddPoi,
                  mini: true,
                  child: const Icon(Icons.add_location),
                ),

              const SizedBox(height: 0),

              Row(
                children: [
                  // User Actions Bar
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    child: userActionsExpanded
                        ? UserActionsBar(
                            onClose: () =>
                                setState(() => userActionsExpanded = false),
                            onChangeStyle: widget.onChangeStyle,
                          )
                        : const SizedBox.shrink(),
                  ),

                  // Show User Actions Bar
                  FloatingActionButton(
                    heroTag: "userActions",
                    mini: true,
                    onPressed: () {
                      setState(
                        () => userActionsExpanded = !userActionsExpanded,
                      );
                    },
                    child: const Icon(Icons.person),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
