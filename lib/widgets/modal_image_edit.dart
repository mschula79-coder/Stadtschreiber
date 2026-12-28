import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';
import 'package:stadtschreiber/models/image_entry.dart';
import 'package:stadtschreiber/models/poi.dart';
import 'package:stadtschreiber/provider/image_repository_provider.dart';
import 'package:stadtschreiber/provider/locale_provider.dart';
import 'package:stadtschreiber/provider/poi_repository_provider.dart';
import 'package:stadtschreiber/provider/selected_poi_provider.dart';
import 'package:stadtschreiber/provider/visible_pois_provider.dart';
import 'package:stadtschreiber/services/url_service.dart';
import 'package:stadtschreiber/utils/url_utils.dart';
import 'package:stadtschreiber/utils/language_utils.dart';

class ImageEditModal extends ConsumerStatefulWidget {
  final ImageEntry image;

  const ImageEditModal({super.key, required this.image});

  @override
  ConsumerState<ImageEditModal> createState() => _ImageEditModalState();
}

class _ImageEditModalState extends ConsumerState<ImageEditModal> {
  late final TextEditingController _titleController;
  late final TextEditingController _urlController;
  late final TextEditingController _enteredByController;
  late final TextEditingController _creditsNameController;
  late final TextEditingController _creditsUrlController;
  String? previewUrl;
  bool isFeatured = false;
  late ImageEntry image;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.image.title);
    _urlController = TextEditingController(text: widget.image.url);
    _enteredByController = TextEditingController(text: widget.image.enteredBy);
    _creditsNameController = TextEditingController(
      text: widget.image.creditsName,
    );
    _creditsUrlController = TextEditingController(
      text: widget.image.creditsUrl,
    );
    image = widget.image;
    isFeatured = widget.image.isFeatured;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _urlController.dispose();
    _enteredByController.dispose();
    _creditsNameController.dispose();
    _creditsUrlController.dispose();
    super.dispose();
  }

  Future<void> _save(PointOfInterest selectedPoi) async {
    final title = _titleController.text.trim();
    final url = _urlController.text.trim();
    final enteredBy = _enteredByController.text.trim();
    final creditsName = _creditsNameController.text.trim();
    final creditsUrl = _creditsUrlController.text.trim();

    final locale = ref.read(localeProvider);
    final languageCode = locale.languageCode;
    final countryCode = locale.countryCode;

    if (title.isEmpty || url.isEmpty || enteredBy.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            getText(
              'msgImageEditError',
              languageCode: languageCode,
              countryCode: countryCode,
            ),
          ),
        ),
      );
      return;
    }

    final imageExists = selectedPoi.images.any(
      (entry) => entry.url.trim() == url,
    );

    final featuredChanged = isFeatured != widget.image.isFeatured;

    if (isFeatured && !imageExists) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Bitte das Bild zuerst speichern und anschliessend als Titelbild festlegen.',
          ),
        ),
      );
      return;
    }

    if (!isFeatured && widget.image.isFeatured) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Bitte zuerst ein anderes Bild als Titelbild festlegen.',
          ),
        ),
      );
      return;
    }

    if (featuredChanged && isFeatured) {
      await ref
          .read(poiRepositoryProvider)
          .submitFeaturedImageChange(poiId: selectedPoi.id, imageUrl: url);

      final updatedImages = selectedPoi.images
          .map(
            (entry) => ImageEntry(
              title: entry.title,
              url: entry.url,
              enteredBy: entry.enteredBy,
              creditsName: entry.creditsName,
              creditsUrl: entry.creditsUrl,
              isFeatured: entry.url.trim() == url,
            ),
          )
          .toList(growable: false);

      final updatedPoi = selectedPoi.copyWith(images: updatedImages);

      ref.read(selectedPoiProvider.notifier).setPoi(updatedPoi);
      ref.read(visiblePoisProvider.notifier).replacePoi(updatedPoi);
    }

    image = ImageEntry(
      title: title,
      url: url,
      enteredBy: enteredBy,
      creditsName: creditsName,
      creditsUrl: creditsUrl,
      isFeatured: isFeatured,
    );

    if (!mounted) return;

    Navigator.pop(context, image);
  }

  @override
  Widget build(BuildContext context) {
    final imageRepo = ref.read(imageRepositoryProvider);
    final selectedPoi = ref.watch(selectedPoiProvider);

    final languageCode = ref.watch(localeProvider).languageCode;
    final countryCode = ref.watch(localeProvider).countryCode;

    return AlertDialog(
      title: Text(
        getText(
          "editImageInformation",
          languageCode: languageCode,
          countryCode: countryCode,
        ),
      ),
      content: SingleChildScrollView(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxHeight: 600, // or MediaQuery.of(context).size.height * 0.6
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _titleController,
                decoration: const InputDecoration(
                  labelText: "Titel",
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),

              // URL + Upload
              TextField(
                controller: _urlController,
                decoration: const InputDecoration(
                  labelText: "URL",
                  border: OutlineInputBorder(),
                ),
              ),

              const SizedBox(height: 8),

              Row(
                children: [
                  /* ElevatedButton.icon(
                    icon: const Icon(Icons.link),
                    label: Text(
                      getText("processLink", languageCode: languageCode, countryCode: countryCode),
                    ),
                    onPressed: () async {
                      if (_urlController.text.isNotEmpty) {
                        final linkEntry = await processLink(
                          _urlController.text,
                        );
                        setState(() {
                          _urlController.text = linkEntry;
                        });
                      }
                    },
                  ),

                  const SizedBox(width: 8), */
                  // Bild auswählen
                  ElevatedButton.icon(
                    icon: const Icon(Icons.upload),
                    label: Text(
                      getText(
                        "upload",
                        languageCode: languageCode,
                        countryCode: countryCode,
                      ),
                    ),
                    onPressed: () async {
                      bool rightsConfirmed = false;

                      final confirmed = await showDialog<bool>(
                        context: context,
                        barrierDismissible: false,
                        builder: (dialogContext) {
                          return StatefulBuilder(
                            builder: (context, setDialogState) {
                              return PointerInterceptor(
                                child: AlertDialog(
                                  constraints: const BoxConstraints(
                                    maxWidth: 400,
                                  ),
                                  title: Text(
                                    getText(
                                      'confirmPhotoRights',
                                      languageCode: languageCode,
                                      countryCode: countryCode,
                                    ),
                                  ),
                                  content: SingleChildScrollView(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      mainAxisAlignment:
                                          MainAxisAlignment.start,
                                      children: [
                                        Text(
                                          getText(
                                            'confirmPhotoRightsHeadline',
                                            languageCode: languageCode,
                                            countryCode: countryCode,
                                          ),
                                        ),
                                        const SizedBox(height: 16),
                                        CheckboxListTile(
                                          contentPadding: EdgeInsets.zero,
                                          controlAffinity:
                                              ListTileControlAffinity.leading,
                                          title: Text(
                                            getText(
                                              'confirmPhotoRightsText',
                                              languageCode: languageCode,
                                              countryCode: countryCode,
                                            ),
                                          ),
                                          value: rightsConfirmed,
                                          onChanged: (value) {
                                            setDialogState(() {
                                              rightsConfirmed = value ?? false;
                                            });
                                          },
                                        ),
                                      ],
                                    ),
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () {
                                        Navigator.pop(dialogContext, false);
                                      },
                                      child: const Text('Abbrechen'),
                                    ),
                                    ElevatedButton(
                                      onPressed: rightsConfirmed
                                          ? () {
                                              Navigator.pop(
                                                dialogContext,
                                                true,
                                              );
                                            }
                                          : null,
                                      child: const Text(
                                        'Bestätigen und fortfahren',
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          );
                        },
                      );

                      if (confirmed != true || !mounted) return;

                      final imageEntry = await imageRepo
                          .pickProcessAndUploadImage();

                      if (imageEntry == null || !mounted) return;

                      setState(() {
                        image = imageEntry;
                        _urlController.text = imageEntry.url;
                        _titleController.text = getFilenameNoExtensionFromUrl(
                          imageEntry.url,
                        );
                        previewUrl = imageEntry.url;
                      });
                    },
                  ),
                ],
              ),

              const SizedBox(height: 12),

              // Preview image
              if (previewUrl != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.network(
                      previewUrl!,
                      height: 180,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),

              const SizedBox(height: 12),

              // Bildautor
              TextField(
                controller: _enteredByController,
                readOnly: true,
                decoration: const InputDecoration(
                  labelText: "Bild eingetragen von",
                  border: OutlineInputBorder(),
                ),
              ),

              const SizedBox(height: 12),

              // Credits name
              TextField(
                controller: _creditsNameController,
                decoration: const InputDecoration(
                  labelText: "Credits Name",
                  border: OutlineInputBorder(),
                ),
              ),

              const SizedBox(height: 12),

              // Credits url
              TextField(
                controller: _creditsUrlController,
                decoration: const InputDecoration(
                  labelText: "Credits Link",
                  border: OutlineInputBorder(),
                ),
              ),

              const SizedBox(height: 12),

              SwitchListTile(
                title: const Text('Featured Image'),
                value: isFeatured,
                tileColor: Colors.white,
                onChanged: (newValue) {
                  setState(() {
                    isFeatured = newValue;
                  });
                },
              ),
            ],
          ),
        ),
      ),

      // Buttons speichern und abbrechen
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(
            getText(
              "cancel",
              languageCode: languageCode,
              countryCode: countryCode,
            ),
          ),
        ),
        ElevatedButton(
          onPressed: selectedPoi == null
              ? null
              : () async {
                  await _save(selectedPoi);
                },
          child: Text(
            getText(
              "save",
              languageCode: languageCode,
              countryCode: countryCode,
            ),
          ),
        ),
      ],
    );
  }

  Future<String> processLink(String uri) async {
    if (isGoogleDriveLink(uri)) {
      final googleUri = convertGoogleDriveToDirectImageUrl(uri);
      if (googleUri == null) return '';
      return googleUri;
    }

    return uri;
  }
}
