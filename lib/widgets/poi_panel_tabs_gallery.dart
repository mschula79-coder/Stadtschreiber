import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:stadtschreiber/models/image_entry.dart';
import 'package:stadtschreiber/provider/app_state_provider.dart';
import 'package:stadtschreiber/provider/poi_repository_provider.dart';
import 'package:stadtschreiber/provider/selected_poi_provider.dart';
import 'package:stadtschreiber/provider/supabase_user_state_provider.dart';
import 'package:stadtschreiber/utils/image_utils.dart';
import 'package:stadtschreiber/widgets/_editable_list.dart';
import 'package:stadtschreiber/widgets/modal_image_edit.dart';
import 'package:stadtschreiber/widgets/modal_poi_photo_gallery.dart';
import 'package:url_launcher/url_launcher.dart';

class PoiPanelGalleryTab extends ConsumerWidget {
  const PoiPanelGalleryTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedPoi = ref.watch(selectedPoiProvider);
    final user = ref.watch(supabaseUserStateProvider);
    final username = user.username;
    final panelHeight = ref.read(appStateProvider).panelHeight;
    final isLocalGuide = user.isLocalGuide;

    final isEditModeEnabled =
        ref.watch(appStateProvider).isPoiEditMode && isLocalGuide;

    final galleryImages = selectedPoi!.images.toList();

    final featuredImages = selectedPoi.images
        .where((image) => image.isFeatured)
        .toList(growable: false);

    final featuredUrl = featuredImages.isNotEmpty
        ? featuredImages.first.url
        : null;

    final imageUrlsNotFeatured = selectedPoi.images
        .where((image) => !image.isFeatured)
        .map((image) => image.url)
        .toList(growable: false);

    final imageUrls = selectedPoi.images
        .map((image) => image.url)
        .toList(growable: false);

    return SingleChildScrollView(
      child: Padding(
        padding: EdgeInsets.fromLTRB(10, 15, 10, 5),
        child: Column(
          children: [
            // Featured image
            if (featuredUrl == null || featuredUrl.isEmpty) ...[
              const SizedBox.shrink(),
            ] else ...[
              GestureDetector(
                onTap: () => PoiPhotoGalleryModal.open(
                  context,
                  imageUrls: imageUrls,
                  initialUrl: featuredUrl,
                  images: selectedPoi.images,
                ),
                child: FutureBuilder<Size>(
                  future: getImageSize(featuredUrl),
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return SizedBox(
                        height: 200,
                        child: Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.broken_image_outlined, size: 40),
                              const SizedBox(height: 8),
                              const Text('Bild konnte nicht geladen werden'),
                              const SizedBox(height: 8),
                              Text(
                                snapshot.error.toString(),
                                textAlign: TextAlign.center,
                                style: const TextStyle(fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    if (!snapshot.hasData) {
                      return const SizedBox(
                        height: 200,
                        child: Center(child: CircularProgressIndicator()),
                      );
                    }

                    final size = snapshot.data!;

                    if (size.width <= 0 || size.height <= 0) {
                      return const SizedBox(
                        height: 200,
                        child: Center(child: Text('Ungültige Bildabmessungen')),
                      );
                    }

                    final aspectRatio = size.width / size.height;
                    final isPortrait = size.height > size.width;

                    return Column(
                      children: [
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxHeight: isPortrait
                                ? panelHeight * 0.705
                                : double.infinity,
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: AspectRatio(
                              aspectRatio: aspectRatio,
                              child: Image.network(
                                featuredUrl,
                                fit: BoxFit.cover,
                                alignment: Alignment.topCenter,
                                errorBuilder: (context, error, stackTrace) {
                                  return const Center(
                                    child: Icon(
                                      Icons.broken_image_outlined,
                                      size: 40,
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 15),
                      ],
                    );
                  },
                ),
              ),
            ],
            // Liste mit ImageUrls
            if (isEditModeEnabled) ...[
              EditableList<ImageEntry>(
                items: galleryImages,
                isEditModeEnabled: isEditModeEnabled,
                onAdd: () async {
                  final newEntry = await showDialog<ImageEntry>(
                    context: context,
                    barrierDismissible: false,
                    builder: (_) => ImageEditModal(
                      image: ImageEntry(
                        title: '',
                        url: '',
                        enteredBy: username,
                        creditsName: '',
                        creditsUrl: '',
                        isFeatured: false
                      ),
                    ),
                  );

                  if (newEntry == null) {
                    return null;
                  }

                  final currentPoi = ref.read(selectedPoiProvider);

                  if (currentPoi == null) {
                    throw StateError('Kein POI ausgewählt.');
                  }

                  final path = newEntry.url.trim();

                  if (path.isEmpty) {
                    throw StateError('Das Bild besitzt keinen gültigen Pfad.');
                  }

                  final imageData = Map<String, dynamic>.from(
                    newEntry.toJson(),
                  );

                  imageData['path'] = path;

                  await ref
                      .read(poiRepositoryProvider)
                      .submitPoiDataChange(
                        poiId: currentPoi.id,
                        field: 'images',
                        operation: 'add',
                        path: path,
                        value: imageData,
                      );

                  final updatedImages = [...currentPoi.images, newEntry];

                  ref
                      .read(selectedPoiProvider.notifier)
                      .setPoi(currentPoi.copyWith(images: updatedImages));

                  return newEntry;
                },
                onEdit: (entry) async {
                  final updatedEntry = await showDialog<ImageEntry>(
                    context: context,
                    barrierDismissible: false,
                    builder: (_) => ImageEditModal(
                      image: ImageEntry(
                        title: entry.title,
                        url: entry.url,
                        enteredBy: entry.enteredBy,
                        creditsName: entry.creditsName ?? '',
                        creditsUrl: entry.creditsUrl ?? '',
                        isFeatured: entry.isFeatured,
                      ),
                    ),
                  );

                  if (updatedEntry == null) {
                    return null;
                  }

                  final currentPoi = ref.read(selectedPoiProvider);

                  if (currentPoi == null) {
                    throw StateError('Kein POI ausgewählt.');
                  }

                  final oldPath = entry.url.trim();
                  final newPath = updatedEntry.url.trim();

                  if (oldPath.isEmpty || newPath.isEmpty) {
                    throw StateError('Ungültiger Bildpfad.');
                  }

                  final oldData = Map<String, dynamic>.from(entry.toJson());

                  final newData = Map<String, dynamic>.from(
                    updatedEntry.toJson(),
                  );

                  oldData['path'] = oldPath;
                  newData['path'] = newPath;

                  if (oldData == newData) {
                    return entry;
                  }

                  final repository = ref.read(poiRepositoryProvider);

                  await repository.submitPoiDataChange(
                    poiId: currentPoi.id,
                    field: 'images',
                    operation: 'remove',
                    path: oldPath,
                  );

                  await repository.submitPoiDataChange(
                    poiId: currentPoi.id,
                    field: 'images',
                    operation: 'add',
                    path: newPath,
                    value: newData,
                  );

                  final updatedImages = currentPoi.images
                      .map((image) {
                        return image.url == entry.url ? updatedEntry : image;
                      })
                      .toList(growable: false);

                  ref
                      .read(selectedPoiProvider.notifier)
                      .setPoi(currentPoi.copyWith(images: updatedImages));

                  return updatedEntry;
                },
                onDelete: (entry) async {
                  final currentPoi = ref.read(selectedPoiProvider);

                  if (currentPoi == null) {
                    throw StateError('Kein POI ausgewählt.');
                  }

                  final path = entry.url.trim();

                  if (path.isEmpty) {
                    throw StateError('Das Bild besitzt keinen gültigen Pfad.');
                  }

                  if (entry.isFeatured) {
                    throw StateError(
                      'Das aktuelle Titelbild kann nicht gelöscht werden. '
                      'Bitte zuerst ein anderes Bild als Titelbild festlegen.',
                    );
                  }

                  await ref
                      .read(poiRepositoryProvider)
                      .submitPoiDataChange(
                        poiId: currentPoi.id,
                        field: 'images',
                        operation: 'remove',
                        path: path,
                      );

                  final updatedImages = currentPoi.images
                      .where((image) => image.url.trim() != path)
                      .toList(growable: false);

                  ref
                      .read(selectedPoiProvider.notifier)
                      .setPoi(currentPoi.copyWith(images: updatedImages));
                },
                itemBuilder: (entry) {
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(0, 0, 0, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,

                      children: [
                        InkWell(
                          onTap: () => launchUrl(Uri.parse(entry.url)),
                          child: Text(
                            entry.title,
                            style: const TextStyle(
                              fontWeight: FontWeight.normal,
                              fontSize: 16,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ],
            // Image previews without featured image

            if (imageUrls.isNotEmpty) ...[
              Padding(
                padding: EdgeInsets.only(bottom: 15),
                child: GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: 4,
                    mainAxisSpacing: 4,
                  ),
                  itemCount: imageUrlsNotFeatured.length,
                  itemBuilder: (context, index) {
                    final url = imageUrlsNotFeatured[index];
                    return GestureDetector(
                      onTap: () => PoiPhotoGalleryModal.open(
                        context,
                        imageUrls: imageUrls,
                        initialUrl: url,
                        images: selectedPoi.images,
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: Image.network(url, fit: BoxFit.cover),
                      ),
                    );
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
