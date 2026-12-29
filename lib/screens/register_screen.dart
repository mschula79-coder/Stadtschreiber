import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stadtschreiber/main.dart' show supportedLocales;
import 'package:stadtschreiber/provider/locale_provider.dart';
import 'package:stadtschreiber/provider/supabase_user_state_provider.dart';
import 'package:stadtschreiber/utils/language_utils.dart';
import 'package:stadtschreiber/widgets/_icon_getter.dart';
import 'package:stadtschreiber/widgets/auth_error_message.dart';
import 'package:stadtschreiber/widgets/modal_message_box.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

enum RegistrationType { user, localGuide }

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  static const String _backgroundImageUrl =
      'https://pub-a3b6ec9e27e54bfa8694c78d3794399e.r2.dev/blick_von_dreirosenbruecke_1778771451102.webp';

  final usernameController = TextEditingController();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  RegistrationType registrationType = RegistrationType.user;

  bool loading = false;
  bool checkEmail = false;
  String? errorMessage;

  bool localGuideRequirementsAccepted = false;

  @override
  void initState() {
    super.initState();

    final appUser = ref.read(supabaseUserStateProvider);

    if (!appUser.isGuest) {
      registrationType = RegistrationType.localGuide;
    }
  }

  @override
  void dispose() {
    usernameController.dispose();
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final languageCode = ref.watch(localeProvider).languageCode;
    final countryCode = ref.watch(localeProvider).countryCode;
    final appUser = ref.watch(supabaseUserStateProvider);

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: Image.network(
              _backgroundImageUrl,
              fit: BoxFit.cover,
              alignment: Alignment.center,
              filterQuality: FilterQuality.high,
              errorBuilder: (context, error, stackTrace) {
                return ColoredBox(color: Theme.of(context).colorScheme.surface);
              },
            ),
          ),
          Positioned.fill(
            child: ColoredBox(color: Colors.black.withValues(alpha: 0.42)),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Container(
                    padding: const EdgeInsets.all(32),
                    decoration: BoxDecoration(
                      color: Theme.of(
                        context,
                      ).colorScheme.surface.withValues(alpha: 0.75),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        buildLanguageDropdown(context, ref),

                        const SizedBox(height: 30),

                        Text(
                          getText(
                            'registerAs',
                            countryCode: countryCode,
                            languageCode: languageCode,
                          ),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 36,
                            fontWeight: FontWeight.w300,
                          ),
                        ),
                        const SizedBox(height: 20),

                        SegmentedButton<RegistrationType>(
                          segments: [
                            ButtonSegment(
                              value: RegistrationType.user,
                              label: Text(
                                getText(
                                  'user',
                                  countryCode: countryCode,
                                  languageCode: languageCode,
                                ),
                              ),
                              icon: Icon(Icons.person_outline),
                            ),
                            if (appUser.isUser)
                              ButtonSegment(
                                value: RegistrationType.localGuide,
                                label: Text(
                                  getText(
                                    'localGuide',
                                    countryCode: countryCode,
                                    languageCode: languageCode,
                                  ),
                                ),
                                icon: Icon(Icons.explore),
                              ),
                          ],
                          selected: {registrationType},
                          onSelectionChanged: (selection) {
                            appUser.isGuest
                                ? setState(() {
                                    registrationType = selection.first;
                                  })
                                : null;
                          },
                        ),

                        const SizedBox(height: 20),

                        registrationType == RegistrationType.localGuide
                            ? Text(
                                getText(
                                  'localGuideDescription',
                                  countryCode: countryCode,
                                  languageCode: languageCode,
                                ),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w300,
                                ),
                              )
                            : SizedBox.shrink(),
                        if (registrationType ==
                            RegistrationType.localGuide) ...[
                          Text(
                            getText(
                              'localGuideDescription',
                              countryCode: countryCode,
                              languageCode: languageCode,
                            ),
                          ),

                          CheckboxListTile(
                            value: localGuideRequirementsAccepted,
                            onChanged: (value) async {
                              if (value != true) {
                                setState(() {
                                  localGuideRequirementsAccepted = false;
                                });
                                return;
                              }

                              final accepted = await showDialog<bool>(
                                context: context,
                                builder: (dialogContext) {
                                  final checks = List<bool>.filled(7, false);

                                  return StatefulBuilder(
                                    builder: (context, setDialogState) {
                                      final allChecked = checks.every((e) => e);

                                      return AlertDialog(
                                        title: Text(
                                          getText(
                                            'localGuideCommitment',
                                            countryCode: countryCode,
                                            languageCode: languageCode,
                                          ),
                                        ),
                                        content: SizedBox(
                                          width: 500,
                                          child: SingleChildScrollView(
                                            child: Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                CheckboxListTile(
                                                  value: checks[0],
                                                  onChanged: (value) {
                                                    setDialogState(() {
                                                      checks[0] =
                                                          value ?? false;
                                                    });
                                                  },
                                                  title: Text(
                                                    getText(
                                                      'localGuideCommitment1',
                                                      countryCode: countryCode,
                                                      languageCode:
                                                          languageCode,
                                                    ),
                                                  ),
                                                ),
                                                CheckboxListTile(
                                                  value: checks[1],
                                                  onChanged: (value) {
                                                    setDialogState(() {
                                                      checks[1] =
                                                          value ?? false;
                                                    });
                                                  },
                                                  title: Text(
                                                    getText(
                                                      'localGuideCommitment2',
                                                      countryCode: countryCode,
                                                      languageCode:
                                                          languageCode,
                                                    ),
                                                  ),
                                                ),
                                                CheckboxListTile(
                                                  value: checks[2],
                                                  onChanged: (value) {
                                                    setDialogState(() {
                                                      checks[2] =
                                                          value ?? false;
                                                    });
                                                  },
                                                  title: Text(
                                                    getText(
                                                      'localGuideCommitment3',
                                                      countryCode: countryCode,
                                                      languageCode:
                                                          languageCode,
                                                    ),
                                                  ),
                                                ),
                                                CheckboxListTile(
                                                  value: checks[3],
                                                  onChanged: (value) {
                                                    setDialogState(() {
                                                      checks[3] =
                                                          value ?? false;
                                                    });
                                                  },
                                                  title: Text(
                                                    getText(
                                                      'localGuideCommitment4',
                                                      countryCode: countryCode,
                                                      languageCode:
                                                          languageCode,
                                                    ),
                                                  ),
                                                ),
                                                CheckboxListTile(
                                                  value: checks[4],
                                                  onChanged: (value) {
                                                    setDialogState(() {
                                                      checks[4] =
                                                          value ?? false;
                                                    });
                                                  },
                                                  title: Text(
                                                    getText(
                                                      'localGuideCommitment5',
                                                      countryCode: countryCode,
                                                      languageCode:
                                                          languageCode,
                                                    ),
                                                  ),
                                                ),
                                                CheckboxListTile(
                                                  value: checks[5],
                                                  onChanged: (value) {
                                                    setDialogState(() {
                                                      checks[5] =
                                                          value ?? false;
                                                    });
                                                  },
                                                  title: Text(
                                                    getText(
                                                      'localGuideCommitment6',
                                                      countryCode: countryCode,
                                                      languageCode:
                                                          languageCode,
                                                    ),
                                                  ),
                                                ),
                                                CheckboxListTile(
                                                  value: checks[6],
                                                  onChanged: (value) {
                                                    setDialogState(() {
                                                      checks[6] =
                                                          value ?? false;
                                                    });
                                                  },
                                                  title: Text(
                                                    getText(
                                                      'localGuideCommitment7',
                                                      countryCode: countryCode,
                                                      languageCode:
                                                          languageCode,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        actions: [
                                          TextButton(
                                            onPressed: () {
                                              Navigator.of(
                                                dialogContext,
                                              ).pop(false);
                                            },
                                            child: Text(
                                              getText(
                                                'cancel',
                                                countryCode: countryCode,
                                                languageCode: languageCode,
                                              ),
                                            ),
                                          ),
                                          ElevatedButton(
                                            onPressed: allChecked
                                                ? () {
                                                    Navigator.of(
                                                      dialogContext,
                                                    ).pop(true);
                                                  }
                                                : null,
                                            child: Text(
                                              getText(
                                                'accept',
                                                countryCode: countryCode,
                                                languageCode: languageCode,
                                              ),
                                            ),
                                          ),
                                        ],
                                      );
                                    },
                                  );
                                },
                              );

                              if (!mounted) {
                                return;
                              }

                              setState(() {
                                localGuideRequirementsAccepted =
                                    accepted ?? false;
                              });
                            },
                            title: Text(
                              getText(
                                'localGuideCommitment8',
                                languageCode: languageCode,
                                countryCode: countryCode,
                              ),
                            ),
                          ),
                        ] else
                          Text(
                            getText(
                              'userRegistrationInfo',
                              languageCode: languageCode,
                              countryCode: countryCode,
                            ),
                          ),

                        const SizedBox(height: 16),

                        if (appUser.isGuest) ...[
                          TextField(
                            controller: usernameController,
                            textInputAction: TextInputAction.next,
                            decoration: InputDecoration(
                              labelText: getText(
                                'username',
                                languageCode: languageCode,
                                countryCode: countryCode,
                              ),
                              border: const OutlineInputBorder(),
                              filled: true,
                              fillColor: Theme.of(context).colorScheme.surface,
                            ),
                          ),

                          const SizedBox(height: 16),

                          TextField(
                            controller: emailController,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            decoration: InputDecoration(
                              labelText: getText(
                                'email',
                                languageCode: languageCode,
                                countryCode: countryCode,
                              ),
                              border: const OutlineInputBorder(),
                              filled: true,
                              fillColor: Theme.of(context).colorScheme.surface,
                            ),
                          ),

                          const SizedBox(height: 16),

                          TextField(
                            controller: passwordController,
                            obscureText: true,
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) {
                              if (!loading) {
                                _register();
                              }
                            },
                            decoration: InputDecoration(
                              labelText: getText(
                                'password',
                                languageCode: languageCode,
                                countryCode: countryCode,
                              ),
                              border: const OutlineInputBorder(),
                              filled: true,
                              fillColor: Theme.of(context).colorScheme.surface,
                            ),
                          ),

                          const SizedBox(height: 16),

                          if (errorMessage != null)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 16),
                              child: Text(
                                errorMessage!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: Colors.red),
                              ),
                            ),

                          if (checkEmail)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 16),
                              child: Text(
                                getText(
                                  'registrationEmailNotice',
                                  languageCode: languageCode,
                                  countryCode: countryCode,
                                ),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onPrimaryContainer,
                                ),
                              ),
                            ),

                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              onPressed: () {
                                loading ? null : _register();
                              },
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: loading
                                    ? const SizedBox(
                                        height: 18,
                                        width: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : Text(
                                        registrationType ==
                                                RegistrationType.localGuide
                                            ? getText(
                                                'registerAsLocalGuide',
                                                languageCode: languageCode,
                                                countryCode: countryCode,
                                              )
                                            : getText(
                                                'registerAsUser',
                                                languageCode: languageCode,
                                                countryCode: countryCode,
                                              ),
                                      ),
                              ),
                            ),
                          ),

                          const SizedBox(height: 12),
                        ] else ...[
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              onPressed: () {
                                loading ? null : _registerAsLocalGuide();
                              },
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: loading
                                    ? const SizedBox(
                                        height: 18,
                                        width: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : Text(
                                        getText(
                                          'registerAsLocalGuide',
                                          languageCode: languageCode,
                                          countryCode: countryCode,
                                        ),
                                      ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],

                        TextButton.icon(
                          onPressed: loading ? null : _resendConfirmationEmail,
                          icon: const Icon(Icons.mark_email_unread_outlined),
                          label: Text(
                            getText(
                              'authResendConfirmationEmail',
                              languageCode: languageCode,
                              countryCode: countryCode,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),

                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton(
                            onPressed: () {
                              Navigator.pushReplacementNamed(context, '/login');

                            },
                            child: Padding(
                              padding: EdgeInsets.all(12),
                              child: Text(
                                getText(
                                  'backToLogin',
                                  languageCode: languageCode,
                                  countryCode: countryCode,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _register() async {
    if (!mounted || loading) return;

    final languageCode = ref.read(localeProvider).languageCode;
    final countryCode = ref.read(localeProvider).countryCode;

    if (registrationType == RegistrationType.localGuide &&
        !localGuideRequirementsAccepted) {
      setState(() {
        errorMessage = getText(
          'localGuideRequirementsNotAccepted',
          languageCode: languageCode,
          countryCode: countryCode,
        );
      });
      return;
    }

    if (passwordController.text.trim().length < 8) {
      setState(() {
        errorMessage = getText(
          'passwordTooShort',
          languageCode: languageCode,
          countryCode: countryCode,
        );
      });
      return;
    }

    final username = usernameController.text.trim();

    if (username.isEmpty) {
      await messageBox(
        context,
        getText(
          'usernameRequired',
          languageCode: languageCode,
          countryCode: countryCode,
        ),
        getText('note', languageCode: languageCode, countryCode: countryCode),
      );
      return;
    }

    final email = emailController.text.trim().toLowerCase();

    setState(() {
      loading = true;
      errorMessage = null;
      checkEmail = false;
    });

    try {
      final usernameTaken =
          await Supabase.instance.client.rpc(
                'is_username_taken',
                params: {'p_username': username},
              )
              as bool;

      if (!mounted) return;

      if (usernameTaken) {
        setState(() {
          errorMessage = getText(
            'usernameTaken',
            languageCode: languageCode,
            countryCode: countryCode,
          );
        });
        return;
      }

      final response = await Supabase.instance.client.auth.signUp(
        email: email,
        password: passwordController.text,
        emailRedirectTo: getAuthRedirectUrl(),
        data: {'username': username, 'role': 'user'},
      );

      if (response.user == null) {
        throw AuthException(
          getText(
            'authRegistrationFailed',
            languageCode: languageCode,
            countryCode: countryCode,
          ),
        );
      }

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('last_email', email);

      if (!mounted) return;

      setState(() {
        checkEmail = response.session == null;
      });
    } on AuthException catch (error) {
      if (!mounted) return;

      final alreadyRegistered =
          error.code == 'user_already_exists' ||
          error.message.toLowerCase().contains('already registered');

      if (alreadyRegistered) {
        setState(() {
          checkEmail = true;
          errorMessage = null;
        });
      } else {
        setState(() {
          errorMessage = getAuthErrorMessage(
            error,
            languageCode,
            countryCode,
            operation: AuthOperation.registration,
          );
        });
      }
    } catch (error) {
      if (!mounted) return;

      setState(() {
        errorMessage = getAuthErrorMessage(
          error,
          languageCode,
          countryCode,
          operation: AuthOperation.registration,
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

  Future<void> _registerAsLocalGuide() async {
    if (!mounted) {
      return;
    }

    if (!localGuideRequirementsAccepted) {
      setState(() {
        errorMessage = getText(
          'localGuideRequirementsNotAccepted',
          languageCode: ref.read(localeProvider).languageCode,
          countryCode: ref.read(localeProvider).countryCode,
        );
      });
      return;
    }

    final appUser = ref.read(supabaseUserStateProvider);

    if (appUser.isGuest) {
      setState(() {
        errorMessage = getText(
          'loginRequired',
          languageCode: ref.read(localeProvider).languageCode,
          countryCode: ref.read(localeProvider).countryCode,
        );
      });
      return;
    }

    setState(() {
      loading = true;
      errorMessage = null;
    });

    try {
      await Supabase.instance.client.rpc('register_as_local_guide');

      await ref.read(supabaseUserStateProvider.notifier).loadProfile();

      if (!mounted) {
        return;
      }

      await messageBox(
        context,
        '${getText('localGuideRegistrationSuccess', languageCode: ref.read(localeProvider).languageCode, countryCode: ref.read(localeProvider).countryCode)} ${appUser.username}!',
        getText(
          'note',
          languageCode: ref.read(localeProvider).languageCode,
          countryCode: ref.read(localeProvider).countryCode,
        ),
      );
      if (!mounted) {
        return;
      }
      Navigator.pushReplacementNamed(context, '/map');
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        errorMessage = getText(
          'authRoleUpdateFailed',
          languageCode: ref.read(localeProvider).languageCode,
          countryCode: ref.read(localeProvider).countryCode,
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

  Widget buildLanguageDropdown(BuildContext context, WidgetRef ref) {
    final currentLocale = ref.watch(localeProvider);

    final colorScheme = Theme.of(context).colorScheme;

    return Material(
      color: colorScheme.surfaceContainer,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: DropdownButtonHideUnderline(
        child: DropdownButton<Locale>(
          value: currentLocale,
          isDense: true,
          borderRadius: BorderRadius.circular(20),
          dropdownColor: colorScheme.surfaceContainer,
          iconEnabledColor: colorScheme.primary,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          onChanged: (locale) {
            if (locale == null) {
              return;
            }

            ref.read(localeProvider.notifier).state = locale;
          },
          selectedItemBuilder: (context) {
            return supportedLocales.map((locale) {
              return Center(
                child: getIcon(
                  locale.countryCode ?? locale.languageCode,
                  24,
                  colorScheme.onSurface,
                ),
              );
            }).toList();
          },
          items: supportedLocales.map((locale) {
            return DropdownMenuItem<Locale>(
              value: locale,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  getIcon(
                    locale.countryCode ?? locale.languageCode,
                    24,
                    colorScheme.onSurface,
                  ),
                ],
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  String getAuthRedirectUrl() {
    if (kIsWeb) {
      final host = Uri.base.host;

      if (host == 'localhost' || host == '127.0.0.1') {
        return Uri.base.origin;
      }

      return 'https://stadtschreiber.app';
    }

    return 'stadtschreiber://auth-callback';
  }

  Future<void> _resendConfirmationEmail() async {
    if (!mounted || loading) {
      return;
    }

    final email = emailController.text.trim().toLowerCase();

    if (email.isEmpty || !email.contains('@')) {
      setState(() {
        errorMessage = getText(
          'authEmailNotValid',
          languageCode: ref.read(localeProvider).languageCode,
          countryCode: ref.read(localeProvider).countryCode,
        );
      });
      return;
    }

    setState(() {
      loading = true;
      errorMessage = null;
    });

    try {
      await Supabase.instance.client.auth.resend(
        type: OtpType.signup,
        email: email,
      );

      if (!mounted) {
        return;
      }

      await messageBox(
        context,
        getText(
          'authEmailConfirmationSent',
          languageCode: ref.read(localeProvider).languageCode,
          countryCode: ref.read(localeProvider).countryCode,
        ),
        getText(
          'note',
          languageCode: ref.read(localeProvider).languageCode,
          countryCode: ref.read(localeProvider).countryCode,
        ),
      );
    } on AuthException catch (error) {
      if (!mounted) {
        return;
      }

      final locale = ref.read(localeProvider);

      setState(() {
        errorMessage = getAuthErrorMessage(
          error,
          locale.languageCode,
          locale.countryCode,
          operation: AuthOperation.emailConfirmation,
        );
      });
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        errorMessage = getText(
          'authEmailConfirmationFailed',
          languageCode: ref.read(localeProvider).languageCode,
          countryCode: ref.read(localeProvider).countryCode,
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
