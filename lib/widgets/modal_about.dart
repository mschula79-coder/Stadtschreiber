import 'package:flutter/material.dart';
import 'package:stadtschreiber/widgets/modal_photo_gallery.dart';
import 'package:http/http.dart' as http;

class AboutModal {
  static void open(
    BuildContext context, {
    required String baseUrl,
    int initialIndex = 0,
    String filePrefix = 'Folie',
    String fileExtension = 'JPG',
    int maxImages = 100,
  }) async {
    final normalizedBaseUrl = baseUrl.trim().replaceFirst(
  RegExp(r'/+$'),
  '',
);

if (normalizedBaseUrl.isEmpty || maxImages <= 0) {
  return;
}

final imageUrls = <String>[];
final client = http.Client();

try {
  for (var number = 1; number <= maxImages; number++) {
    final url =
        '$normalizedBaseUrl/$filePrefix$number.$fileExtension';

    final response = await client
        .head(Uri.parse(url))
        .timeout(const Duration(seconds: 5));

    if (response.statusCode != 200) {
      break;
    }

    imageUrls.add(url);
  }
} catch (error) {
  debugPrint('Fehler beim Ermitteln der Bilder: $error');
} finally {
  client.close();
}

if (!context.mounted || imageUrls.isEmpty) {
  return;
}

final safeInitialIndex = initialIndex.clamp(
  0,
  imageUrls.length - 1,
);

PhotoGalleryModal.open(
  context,
  imageUrls: imageUrls,
  initialUrl: imageUrls[safeInitialIndex],
);
}
}
