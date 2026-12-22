import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:iconify_flutter/iconify_flutter.dart';
import 'package:iconify_flutter/icons/mdi.dart';
import 'package:stadtschreiber/main.dart';
import 'package:stadtschreiber/provider/app_state_provider.dart';
import 'package:stadtschreiber/provider/locale_provider.dart';
import 'package:stadtschreiber/provider/supabase_user_state_provider.dart';
import 'package:stadtschreiber/provider/user_profile_repository_provider.dart';
import 'package:stadtschreiber/screens/change_requests_screen.dart';
import 'package:stadtschreiber/screens/osm_poi_import_screen.dart';
import 'package:stadtschreiber/utils/language_utils.dart';
import 'package:stadtschreiber/widgets/_icon_getter.dart';
import 'package:stadtschreiber/widgets/auth_error_message.dart';
import 'package:stadtschreiber/widgets/modal_user_edit.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class UserActionsBar extends ConsumerWidget {
  final VoidCallback onClose;
  final VoidCallback onChangeStyle;

  const UserActionsBar({
    super.key,
    required this.onClose,
    required this.onChangeStyle,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appUser = ref.watch(supabaseUserStateProvider);

    final isAdminViewEnabled = ref.watch(
      appStateProvider.select((state) => state.isAdminViewEnabled),
    );

    final languageCode = ref.watch(localeProvider).languageCode;
    final countryCode = ref.watch(localeProvider).countryCode;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(32),
        boxShadow: const [BoxShadow(blurRadius: 8, color: Colors.black26)],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          // Guest: return to welcome screen, register as local guide, language, changeStyle
          // User: logout, register as local guide, language, settings, changeStyle
          // LocalGuide, Editor: logout, language, settings, changeStyle
          // Editor, Admin: Change Requests
          // > Admin: logout, language, settings, adminUI, changeStyle
          // Logout button

          appUser.isUser
              ? FloatingActionButton(
                  heroTag: 'Logout',
                  tooltip: getText(
                    'logoutBackToWelcomeTooltip',
                    languageCode: languageCode,
                    countryCode: countryCode,
                  ),
                  mini: true,
                  onPressed: () async {
                    onClose();

                    final navigator = Navigator.of(context);

                    navigator.pushNamedAndRemoveUntil('/welcome', (_) => false);

                    await Supabase.instance.client.auth.signOut();
                  },
                  child: const Icon(Icons.logout),
                )
              : FloatingActionButton(
                  heroTag: 'back-to-welcome-screen',
                  tooltip: getText(
                    'backtowelcome',
                    languageCode: languageCode,
                    countryCode: countryCode,
                  ),
                  mini: true,
                  onPressed: () async {
                    onClose();

                    if (!context.mounted) {
                      return;
                    }

                    Navigator.pushNamedAndRemoveUntil(
                      context,
                      '/welcome',
                      (_) => false,
                    );
                  },
                  child: const Icon(Icons.logout),
                ),

          if (appUser.isGuest)
            FloatingActionButton(
              heroTag: 'register-user-or-local-guide',
              mini: true,
              tooltip: getText(
                'registerTooltip',
                languageCode: languageCode,
                countryCode: countryCode,
              ),
              onPressed: () async {
                onClose();

                if (!context.mounted) {
                  return;
                }

                Navigator.pushNamedAndRemoveUntil(
                  context,
                  '/register',
                  (_) => false,
                );
              },
              child: Iconify(
                Mdi.register_outline,
                size: 24,
                color: Theme.of(context).colorScheme.onPrimaryContainer,
              ),
            ),
          if (appUser.isUser && !appUser.isLocalGuide)
            FloatingActionButton(
              heroTag: 'register-as-local-guide',
              mini: true,
              tooltip: getText(
                'registerTooltip',
                languageCode: languageCode,
                countryCode: countryCode,
              ),

              onPressed: () async {
                onClose();

                if (!context.mounted) {
                  return;
                }

                Navigator.pushNamedAndRemoveUntil(
                  context,
                  '/register',
                  (_) => false,
                );
              },
              child: Iconify(
                Mdi.register_outline,
                size: 24,
                color: Theme.of(context).colorScheme.onPrimaryContainer,
              ),
            ),

          // Language menu button
          const _LanguageMenuButton(),

          // Settings button
          if (appUser.isUser)
            FloatingActionButton(
              heroTag: 'Einstellungen',
              tooltip: getText(
                'preferences',
                languageCode: languageCode,
                countryCode: countryCode,
              ),
              mini: true,
              onPressed: () {
                onClose();

                showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  builder: (sheetContext) {
                    return const _SettingsSheet();
                  },
                );
              },
              child: const Icon(Icons.settings),
            ),

          if (appUser.isEditor)
            FloatingActionButton(
              heroTag: 'changeRequests',
              tooltip: getText(
                'editChangeRequests',
                languageCode: languageCode,
                countryCode: countryCode,
              ),
              mini: true,
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const ChangeRequestsScreen(),
                  ),
                );
              },
              child: Icon(
                isAdminViewEnabled
                    ? Icons.admin_panel_settings
                    : Icons.admin_panel_settings_outlined,
              ),
            ),

          if (appUser.isAdmin)
            FloatingActionButton(
              heroTag: 'admin-ui-toggle',
              tooltip: getText(
                'activateAdminUITooltip',
                languageCode: languageCode,
                countryCode: countryCode,
              ),
              mini: true,
              onPressed: () {
                ref
                    .read(appStateProvider.notifier)
                    .setAdminViewEnabled(!isAdminViewEnabled);
              },
              child: Icon(
                isAdminViewEnabled
                    ? Icons.admin_panel_settings
                    : Icons.admin_panel_settings_outlined,
              ),
            ),

          // Change style button
          FloatingActionButton(
            heroTag: 'kartendesign-toggle',
            tooltip: getText(
              'toggleMapDesign',
              languageCode: languageCode,
              countryCode: countryCode,
            ),
            mini: true,
            onPressed: onChangeStyle,
            child: const Icon(Icons.color_lens_outlined),
          ),
          if (appUser.isAdmin)
            FloatingActionButton(
              heroTag: 'import-pois-from-openstreetmap',
              tooltip: getText(
                'importOSMTooltip',
                languageCode: languageCode,
                countryCode: countryCode,
              ),
              mini: true,
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) {
                      return const OsmPoiImportScreen();
                    },
                  ),
                );
              },
              child: const Icon(Icons.cloud_upload),
            ),
        ],
      ),
    );
  }
}

class _LanguageMenuButton extends ConsumerWidget {
  const _LanguageMenuButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentLocale = ref.watch(localeProvider);
    final languageCode = currentLocale.languageCode;
    final countryCode = currentLocale.countryCode;
    return Builder(
      builder: (buttonContext) {
        return FloatingActionButton(
          heroTag: 'language-selection',
          tooltip: getText(
            'selectLanguage',
            languageCode: languageCode,
            countryCode: countryCode,
          ),
          mini: true,
          onPressed: () async {
            final buttonRenderBox =
                buttonContext.findRenderObject() as RenderBox?;

            final overlayRenderBox =
                Overlay.of(
                      buttonContext,
                      rootOverlay: true,
                    ).context.findRenderObject()
                    as RenderBox?;

            if (buttonRenderBox == null || overlayRenderBox == null) {
              return;
            }

            final buttonPosition = buttonRenderBox.localToGlobal(
              Offset.zero,
              ancestor: overlayRenderBox,
            );

            final buttonSize = buttonRenderBox.size;
            final overlaySize = overlayRenderBox.size;

            const menuItemHeight = 48.0;
            const menuVerticalPadding = 16.0;
            const menuMargin = 8.0;

            final menuHeight =
                supportedLocales.length * menuItemHeight + menuVerticalPadding;

            final preferredTop = buttonPosition.dy - menuHeight - menuMargin;

            final maximumTop = overlaySize.height - menuHeight - menuMargin;

            final menuTop = preferredTop.clamp(
              menuMargin,
              maximumTop < menuMargin ? menuMargin : maximumTop,
            );

            final selectedLocale = await showMenu<Locale>(
              context: buttonContext,
              useRootNavigator: true,
              initialValue: currentLocale,
              position: RelativeRect.fromLTRB(
                buttonPosition.dx,
                menuTop,
                overlaySize.width - buttonPosition.dx - buttonSize.width,
                overlaySize.height - buttonPosition.dy,
              ),
              elevation: 8,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              constraints: const BoxConstraints(minWidth: 180, maxWidth: 220),
              items: supportedLocales.map((locale) {
                final isSelected =
                    locale.languageCode == currentLocale.languageCode &&
                    locale.countryCode == currentLocale.countryCode;

                return PopupMenuItem<Locale>(
                  value: locale,
                  height: menuItemHeight,
                  child: Row(
                    children: [
                      getIcon(_localeIconCode(locale), 24, null),
                      const SizedBox(width: 12),
                      Expanded(child: Text(_localeName(locale))),
                      if (isSelected)
                        Icon(
                          Icons.check,
                          size: 20,
                          color: Theme.of(buttonContext).colorScheme.primary,
                        ),
                    ],
                  ),
                );
              }).toList(),
            );

            if (selectedLocale == null || selectedLocale == currentLocale) {
              return;
            }

            ref.read(localeProvider.notifier).state = selectedLocale;
          },
          child: getIcon(_localeIconCode(currentLocale), 24, null),
        );
      },
    );
  }

  static String _localeIconCode(Locale locale) {
    if (locale.languageCode == 'de' && locale.countryCode == 'CH') {
      return 'CH';
    }

    return locale.countryCode ?? locale.languageCode;
  }

  static String _localeName(Locale locale) {
    if (locale.languageCode == 'de' && locale.countryCode == 'CH') {
      return 'Baseldeutsch';
    }

    switch (locale.languageCode) {
      case 'de':
        return 'Deutsch';
      case 'en':
        return 'English';
      case 'fr':
        return 'Français';
      default:
        return locale.toLanguageTag();
    }
  }
}

class _SettingsSheet extends ConsumerWidget {
  const _SettingsSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(localeProvider);
    final languageCode = locale.languageCode;
    final countryCode = locale.countryCode;

    final userAuth = Supabase.instance.client.auth.currentUser;

    final user = ref.watch(supabaseUserStateProvider);

    if (userAuth == null) {
      return const SizedBox.shrink();
    }

    final role = user.isAdmin
        ? 'Admin'
        : user.isEditor
        ? 'Editor'
        : user.isLocalGuide
        ? 'Local Guide'
        : user.isUser
        ? getText('user', languageCode: languageCode, countryCode: countryCode)
        : getText(
            'guest',
            languageCode: languageCode,
            countryCode: countryCode,
          );

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          24,
          24,
          24,
          MediaQuery.viewInsetsOf(context).bottom + 24,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                getText(
                  'user',
                  languageCode: languageCode,
                  countryCode: countryCode,
                ),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text(
                '${getText('username', languageCode: languageCode, countryCode: countryCode)}: ${user.username}',
              ),
              const SizedBox(height: 8),
              Text(
                '${getText('email', languageCode: languageCode, countryCode: countryCode)}: ${userAuth.email ?? ''}',
              ),
              const SizedBox(height: 8),
              Text(
                '${getText('role', languageCode: languageCode, countryCode: countryCode)}: $role',
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: () async {
                  final email = userAuth.email;

                  if (email == null) {
                    return;
                  }

                  final updatedProfile = await showDialog<List<String>>(
                    context: context,
                    barrierDismissible: false,
                    builder: (_) {
                      return UserEditModal(
                        email: email,
                        username: user.username,
                      );
                    },
                  );

                  if (!context.mounted ||
                      updatedProfile == null ||
                      updatedProfile.length < 2) {
                    return;
                  }

                  final newName = updatedProfile[0].trim();

                  final newEmail = updatedProfile[1].trim();

                  final repository = ref.read(userRepositoryProvider);

                  var changed = false;

                  if (newName.isNotEmpty && newName != user.username) {
                    await repository.updateUsername(newName);

                    changed = true;
                  }

                  if (newEmail.isNotEmpty && newEmail != email) {
                    await repository.updateEmail(newEmail);

                    changed = true;

                    if (!context.mounted) {
                      return;
                    }

                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          getText(
                            'confirmEmail',
                            languageCode: languageCode,
                            countryCode: countryCode,
                          ),
                        ),
                      ),
                    );
                  }

                  if (changed) {
                    await ref
                        .read(supabaseUserStateProvider.notifier)
                        .loadProfile();
                  }
                },
                icon: const Icon(Icons.person),
                label: Text(
                  getText(
                    'editProfile',
                    languageCode: languageCode,
                    countryCode: countryCode,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: () {
                  showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) {
                      return const _ChangePasswordSheet();
                    },
                  );
                },
                icon: const Icon(Icons.lock),
                label: Text(
                  getText(
                    'changePassword',
                    languageCode: languageCode,
                    countryCode: countryCode,
                  ),
                ),
              ),
              const SizedBox(height: 12),

              ElevatedButton.icon(
                onPressed: () async {
                  final confirmed = await showDialog<bool>(
                    context: context,
                    barrierDismissible: false,
                    builder: (dialogContext) {
                      return AlertDialog(
                        icon: Icon(
                          Icons.warning_amber_rounded,
                          size: 48,
                          color: Theme.of(dialogContext).colorScheme.error,
                        ),
                        title: Text(
                          getText(
                            'deleteUserConfirmation',
                            languageCode: languageCode,
                            countryCode: countryCode,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        content: Text(
                          getText(
                            'deleteUserAlert',
                            languageCode: languageCode,
                            countryCode: countryCode,
                          ),

                          textAlign: TextAlign.center,
                        ),
                        actions: [
                          TextButton(
                            onPressed: () {
                              Navigator.of(dialogContext).pop(false);
                            },
                            child: Text(
                              getText(
                                'cancel',
                                languageCode: languageCode,
                                countryCode: countryCode,
                              ),
                            ),
                          ),
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: Theme.of(
                                dialogContext,
                              ).colorScheme.error,
                              foregroundColor: Theme.of(
                                dialogContext,
                              ).colorScheme.onError,
                            ),
                            onPressed: () {
                              Navigator.of(dialogContext).pop(true);
                            },
                            icon: const Icon(Icons.delete_forever),
                            label: Text(
                              getText(
                                'deleteUser',
                                languageCode: languageCode,
                                countryCode: countryCode,
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  );

                  if (confirmed != true || !context.mounted) {
                    return;
                  }

                  final supabase = Supabase.instance.client;
                  final messenger = ScaffoldMessenger.of(context);

                  try {
                    var session = supabase.auth.currentSession;

                    if (session == null) {
                      throw AuthException(
                        getText(
                          'authInvalidLogin',
                          languageCode: languageCode,
                          countryCode: countryCode,
                        ),
                      );
                    }

                    if (session.isExpired) {
                      final refreshResponse = await supabase.auth
                          .refreshSession();

                      session = refreshResponse.session;
                    }

                    if (session == null) {
                      throw AuthException(
                        getText(
                          'authInvalidLogin',
                          languageCode: languageCode,
                          countryCode: countryCode,
                        ),
                      );
                    }

                    final response = await supabase.functions.invoke(
                      'delete-user',
                      headers: <String, String>{
                        'Authorization': 'Bearer ${session.accessToken}',
                      },
                    );

                    if (response.status < 200 || response.status >= 300) {
                      throw StateError(
                        '${getText('authUserDeletionFailed', languageCode: languageCode, countryCode: countryCode)}'
                        'Status: ${response.status}, '
                        'Antwort: ${response.data}',
                      );
                    }

                    await supabase.auth.signOut();

                    if (!context.mounted) {
                      return;
                    }

                    Navigator.pushNamedAndRemoveUntil(
                      context,
                      '/welcome',
                      (_) => false,
                    );
                  } on FunctionException catch (error) {
                    if (!context.mounted) {
                      return;
                    }

                    messenger.showSnackBar(
                      SnackBar(
                        content: Text(
                          '${getText('authUserDeletionFailed', languageCode: languageCode, countryCode: countryCode)}'
                          '${error.details ?? error.reasonPhrase ?? error.status}',
                        ),
                      ),
                    );
                  } on AuthException catch (error) {
                    if (!context.mounted) {
                      return;
                    }

                    messenger.showSnackBar(
                      SnackBar(content: Text(error.message)),
                    );
                  } catch (error) {
                    if (!context.mounted) {
                      return;
                    }

                    messenger.showSnackBar(
                      SnackBar(
                        content: Text(
                          '${getText('authUserDeletionFailed', languageCode: languageCode, countryCode: countryCode)} $error',
                        ),
                      ),
                    );
                  }
                },
                icon: const Icon(Icons.delete_forever),
                label: Text(
                  getText(
                    'deleteUser',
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
}

class _ChangePasswordSheet extends ConsumerStatefulWidget {
  const _ChangePasswordSheet();

  @override
  ConsumerState<_ChangePasswordSheet> createState() {
    return _ChangePasswordSheetState();
  }
}

class _ChangePasswordSheetState extends ConsumerState<_ChangePasswordSheet> {
  final TextEditingController pass1 = TextEditingController();

  final TextEditingController pass2 = TextEditingController();

  String? error;
  bool loading = false;

  @override
  void dispose() {
    pass1.dispose();
    pass2.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final locale = ref.watch(localeProvider);
    final languageCode = locale.languageCode;
    final countryCode = locale.countryCode;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          24,
          24,
          24,
          MediaQuery.viewInsetsOf(context).bottom + 24,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                getText(
                  'changePassword',
                  languageCode: languageCode,
                  countryCode: countryCode,
                ),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              TextField(
                controller: pass1,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: getText(
                    'newPassword',
                    languageCode: languageCode,
                    countryCode: countryCode,
                  ),
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: pass2,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: getText(
                    'confirmPassword',
                    languageCode: languageCode,
                    countryCode: countryCode,
                  ),
                  border: const OutlineInputBorder(),
                ),
              ),
              if (error != null) ...[
                const SizedBox(height: 16),
                Text(error!, style: const TextStyle(color: Colors.red)),
              ],
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: loading ? null : _submitPasswordChange,
                child: loading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(
                        getText(
                          'save',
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

  Future<void> _submitPasswordChange() async {
    final firstPassword = pass1.text.trim();
    final secondPassword = pass2.text.trim();

    final locale = ref.read(localeProvider);
    final languageCode = locale.languageCode;
    final countryCode = locale.countryCode;

    if (firstPassword != secondPassword) {
      setState(() {
        error = getText(
          'passwordsDoNotMatch',
          languageCode: languageCode,
          countryCode: countryCode,
        );
      });

      return;
    }

    if (firstPassword.isEmpty) {
      setState(() {
        error = getText(
          'newPassword',
          languageCode: languageCode,
          countryCode: countryCode,
        );
      });

      return;
    }

    if (firstPassword.length < 8) {
      setState(() {
        error = getText(
          'authPasswordUpdateStatus422',
          languageCode: languageCode,
          countryCode: countryCode,
        );
      });

      return;
    }

    setState(() {
      loading = true;
      error = null;
    });

    try {
      await Supabase.instance.client.auth.updateUser(
        UserAttributes(password: firstPassword),
      );

      if (!mounted) {
        return;
      }

      Navigator.of(context).pop();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            getText(
              'passwordChanged',
              languageCode: languageCode,
              countryCode: countryCode,
            ),
          ),
        ),
      );
    } on AuthException catch (exception) {
      if (!mounted) {
        return;
      }

      setState(() {
        error = getAuthErrorMessage(
          exception,
          languageCode,
          countryCode,
          operation: AuthOperation.passwordUpdate,
        );
      });
    } catch (exception) {
      if (!mounted) {
        return;
      }

      setState(() {
        error = getAuthErrorMessage(
          exception,
          languageCode,
          countryCode,
          operation: AuthOperation.passwordUpdate,
        );
      });
    } finally {
      if (mounted) {
        setState(() {
          loading = false;
        });
      }
    }
  }
}
