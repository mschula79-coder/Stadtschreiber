import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stadtschreiber/main.dart' show supportedLocales;
import 'package:stadtschreiber/provider/locale_provider.dart';
import 'package:stadtschreiber/utils/language_utils.dart';
import 'package:stadtschreiber/widgets/_icon_getter.dart';
import 'package:stadtschreiber/widgets/modal_about.dart';
import 'package:stadtschreiber/widgets/modal_message_box.dart';

class WelcomeScreen extends ConsumerWidget {
  const WelcomeScreen({super.key});

  static const String _backgroundImageUrl =
      'https://pub-a3b6ec9e27e54bfa8694c78d3794399e.r2.dev/blick_von_dreirosenbruecke_1778771451102.webp';

  Future<void> _continueAsGuest(BuildContext context) async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setBool('has_seen_welcome', true);

    if (!context.mounted) {
      return;
    }

    Navigator.pushReplacementNamed(context, '/map');
  }

  Future<void> _openLogin(BuildContext context) async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setBool('has_seen_welcome', true);

    if (!context.mounted) {
      return;
    }

    Navigator.pushNamed(context, '/login');
  }

  Future<void> _openRegister(BuildContext context) async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setBool('has_seen_welcome', true);

    if (!context.mounted) {
      return;
    }

    Navigator.pushNamed(context, '/register');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final languageCode = ref.watch(localeProvider).languageCode;

    final countryCode = ref.watch(localeProvider).countryCode;

    final String aboutUrl =
        'https://pub-f79c7b584e8a408282353176df4c42e6.r2.dev';
    final int aboutImageCount = 14;

    final String becomeTesterUrl =
        'https://pub-5aa263be2c474862888d4d2e780421b7.r2.dev';
    final int becomeTesterImageCount = 7;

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

                        const Text(
                          'Stadtschreiber Basel',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 36,
                            fontWeight: FontWeight.w300,
                          ),
                        ),

                        const SizedBox(height: 20),

                        Text(
                          getText(
                            'slogan',
                            languageCode: languageCode,
                            countryCode: countryCode,
                          ),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w300,
                          ),
                        ),

                        const SizedBox(height: 24),

                        Text(
                          getText(
                            'underConstruction',
                            languageCode: languageCode,
                            countryCode: countryCode,
                          ),
                          textAlign: TextAlign.center,
                        ),

                        const SizedBox(height: 40),

                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () => _openLogin(context),
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Text(getText(
                                    'login',
                                    languageCode: languageCode,
                                    countryCode: countryCode,
                                  )),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Tooltip(
                              message: getText(
                                'userRegistrationInfo',
                                languageCode: languageCode,
                                countryCode: countryCode,
                              ),
                              child: IconButton(
                                icon: const Icon(Icons.info_outline),
                                onPressed: () {
                                  messageBox(
                                    context,
                                    getText(
                                      'loginTooltip',
                                      languageCode: languageCode,
                                      countryCode: countryCode,
                                    ),
                                    getText(
                                      'login',
                                      languageCode: languageCode,
                                      countryCode: countryCode,
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 12),

                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton(
                                onPressed: () => _continueAsGuest(context),
                                child: Padding(
                                  padding: EdgeInsets.all(12),
                                  child: Text(getText(
                                    'continueAsGuest',
                                    languageCode: languageCode,
                                    countryCode: countryCode,
                                  )),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Tooltip(
                              message:
                                  getText(
                                    'continueAsGuestTooltip',
                                    languageCode: languageCode,
                                    countryCode: countryCode,
                                  ),
                              child: IconButton(
                                icon: const Icon(Icons.info_outline),
                                onPressed: () {
                                  messageBox(
                                    context,
                                    getText('continueAsGuestTooltip', languageCode: languageCode, countryCode: countryCode),
                                    getText('note', languageCode: languageCode, countryCode: countryCode),
                                  );
                                },
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 12),

                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton(
                                onPressed: () => _openRegister(context),
                                child: Padding(
                                  padding: EdgeInsets.all(12),
                                  child: Text(getText(
                                    'register',
                                    languageCode: languageCode,
                                    countryCode: countryCode,
                                  )),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Tooltip(
                              message:
                                  getText('userRegistrationInfo', languageCode: languageCode, countryCode: countryCode),
                              child: IconButton(
                                icon: const Icon(Icons.info_outline),
                                onPressed: () {
                                  messageBox(
                                    context,
                                    getText('userRegistrationInfo', languageCode: languageCode, countryCode: countryCode),
                                    getText('register', languageCode: languageCode, countryCode: countryCode),
                                  );
                                },
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 12),

                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton(
                                onPressed: () => _openRegister(context),
                                child: Padding(
                                  padding: EdgeInsets.all(12),
                                  child: Text(getText('registerAsLocalGuide', languageCode: languageCode, countryCode: countryCode),),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Tooltip(
                              message:
                                  getText('localGuideDescription2', languageCode: languageCode, countryCode: countryCode),
                              child: IconButton(
                                icon: const Icon(Icons.info_outline),
                                onPressed: () {
                                  messageBox(
                                    context,
                                    getText('localGuideDescription2', languageCode: languageCode, countryCode: countryCode),
                                    getText('registerAsLocalGuide', languageCode: languageCode, countryCode: countryCode),
                                  );
                                },
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 24),

                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            // About
                            TextButton(
                              style: TextButton.styleFrom(
                                backgroundColor: Theme.of(
                                  context,
                                ).colorScheme.primary,
                                foregroundColor: Theme.of(
                                  context,
                                ).colorScheme.onPrimary,
                              ),
                              onPressed: () {
                                AboutModal.open(
                                  context,
                                  baseUrl: aboutUrl,
                                  imageCount: aboutImageCount,
                                );
                              },
                              child: Text(
                                getText(
                                  'aboutus',
                                  languageCode: languageCode,
                                  countryCode: countryCode,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            TextButton(
                              style: TextButton.styleFrom(
                                backgroundColor: Theme.of(
                                  context,
                                ).colorScheme.primary,
                                foregroundColor: Theme.of(
                                  context,
                                ).colorScheme.onPrimary,
                              ),
                              onPressed: () {
                                AboutModal.open(
                                  context,
                                  baseUrl: becomeTesterUrl,
                                  imageCount: becomeTesterImageCount,
                                );
                              },
                              child: Text(
                                getText(
                                  'becomeTester',
                                  languageCode: languageCode,
                                  countryCode: countryCode,
                                ),
                              ),
                            ),
                          ],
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
}
