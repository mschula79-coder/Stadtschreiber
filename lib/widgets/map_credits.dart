import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:stadtschreiber/provider/locale_provider.dart';
import 'package:stadtschreiber/utils/language_utils.dart';
import 'package:stadtschreiber/widgets/modal_about.dart';
import 'package:stadtschreiber/widgets/modal_message_box.dart';
import 'package:stadtschreiber/widgets/modal_pdf.dart';
import 'package:url_launcher/url_launcher.dart';

class MapCredits extends ConsumerWidget {
  const MapCredits({super.key});

  void _openUrl(String url) async {
    final uri = Uri.parse(url);
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String aboutUrl =
        'https://pub-f79c7b584e8a408282353176df4c42e6.r2.dev';

    final String dataProtectionUrl =
        'https://pub-07d3a5f6f40d46e8b8c9e9ea140c0665.r2.dev/datenschutzerklaerung-stadtschreiber-basel_2026-11-24.pdf';

    return Positioned(
      bottom: 50,
      left: 15,
      child: GestureDetector(
        onTap: () {
          final RenderBox box = context.findRenderObject() as RenderBox;
          final Offset iconPos = box.localToGlobal(Offset.zero);
          final Size iconSize = box.size;
          final Size screen = MediaQuery.of(context).size;

          final languageCode = ref.read(localeProvider).languageCode;
          final countryCode = ref.read(localeProvider).countryCode;

          showDialog(
            context: context,
            barrierColor: Colors.transparent,
            builder: (context) {
              return Stack(
                children: [
                  Positioned(
                    // rechts neben dem Icon
                    left: iconPos.dx + iconSize.width,

                    // untere linke Ecke sitzt oberhalb des Icons
                    bottom: (screen.height - iconPos.dy) + iconSize.height - 30,

                    child: Material(
                      color: Colors.white,
                      elevation: 6,
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        width: 250,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Padding(
                              padding: EdgeInsets.only(bottom: 2),
                              child: Text(
                                "About",
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.black,
                                ),
                              ),
                            ),
                            TextButton(
                              style: TextButton.styleFrom(
                                backgroundColor: Theme.of(
                                  context,
                                ).colorScheme.primary,
                                foregroundColor: Colors.white,
                              ),
                              onPressed: () {
                                AboutModal.open(context, baseUrl: aboutUrl);
                              },
                              child: Text(
                                getText(
                                  'joinus1',
                                  languageCode: languageCode,
                                  countryCode: countryCode,
                                ),
                              ),
                            ),
                            const Padding(
                              padding: EdgeInsets.only(bottom: 8, top: 12),
                              child: Text(
                                "Credits",
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.black,
                                ),
                              ),
                            ),

                            // alphabetisch sortiert
                            _creditItem("DuckServer", "https://duckdns.org"),
                            _creditItem("Iconify", "https://iconify.design"),
                            _creditItem("© MapLibre", "https://maplibre.org"),
                            _creditItem(
                              "Maputnik",
                              "https://maputnik.github.io",
                            ),
                            _creditItem("Nominatim", "https://nominatim.org"),
                            _creditItem(
                              "© OpenStreetMap",
                              "https://www.openstreetmap.org",
                            ),
                            _creditItem(
                              "Overpass API",
                              "https://overpass-api.de",
                            ),
                            _creditItem(
                              "Planetiler",
                              "https://github.com/onthegomap/planetiler",
                            ),
                            _creditItem("Supabase", "https://supabase.com"),
                            _creditItem("Übersetzungen: Copilot", "https://copilot.com"),

                            const Padding(
                              padding: EdgeInsets.only(bottom: 8, top: 12),
                              child: Text(
                                "Impressum",
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.black,
                                ),
                              ),
                            ),
                            Text('Maik Schulte-Althoff'),
                            Text('stadtschreiber.basel@gmail.com'),
                            SizedBox(height: 4),
                            OutlinedButton(
                              onPressed: () {
                                PdfModal.open(
                                  context,
                                  url: dataProtectionUrl,
                                  title: getText(
                                    'dataProtectionStatement',
                                    languageCode: languageCode,
                                    countryCode: countryCode,
                                  ),
                                );
                              },
                              child: Text(
                                getText(
                                  'dataProtectionStatement',
                                  languageCode: languageCode,
                                  countryCode: countryCode,
                                ),
                              ),
                            ),

                            SizedBox(height: 8),

                            OutlinedButton(
                              onPressed: () {
                                messageBox(
                                  context,
                                  'Stadtschreiber Basel stellt Informationen über Orte, Sehenswürdigkeiten und Einrichtungen in Basel und Umgebung bereit.\n\nDie Informationen werden mit Sorgfalt zusammengestellt. Dennoch kann keine Gewähr für ihre jederzeitige Richtigkeit, Vollständigkeit und Aktualität übernommen werden.\n\nEin Teil der Inhalte stammt von Dritten oder wird von registrierten Nutzern bereitgestellt. Stadtschreiber Basel behält sich vor, fehlerhafte oder unangemessene Inhalte zu korrigieren oder zu entfernen.\n\nFür Inhalte externer Websites sind die jeweiligen Betreiber verantwortlich.\n\nDie Nutzung der bereitgestellten Informationen erfolgt in eigener Verantwortung. Eine Haftung wird ausgeschlossen, soweit dies gesetzlich zulässig ist.',
                                  getText(
                                    'liabilityStatement',
                                    languageCode: languageCode,
                                    countryCode: countryCode,
                                  ),
                                );
                              },
                              child: Text(
                                getText(
                                  'liabilityStatement',
                                  languageCode: languageCode,
                                  countryCode: countryCode,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        },
        child: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: const Color(0xFF000000).withValues(alpha: 0.45),
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.info_outline, color: Colors.white, size: 18),
        ),
      ),
    );
  }

  Widget _creditItem(String name, String url) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              name,
              style: const TextStyle(fontSize: 14, color: Colors.black),
            ),
          ),
          InkWell(
            onTap: () => _openUrl(url),
            child: const Icon(Icons.open_in_new, size: 18, color: Colors.blue),
          ),
        ],
      ),
    );
  }
}
