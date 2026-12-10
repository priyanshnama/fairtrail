import 'dart:typed_data';

/// A receipt photo chosen by the user, held in memory until it is uploaded.
class ReceiptImage {
  const ReceiptImage({required this.bytes, required this.extension});

  final Uint8List bytes;

  /// Lower-case file extension without the dot, e.g. `jpg`.
  final String extension;

  String get contentType => switch (extension) {
    'png' => 'image/png',
    'heic' => 'image/heic',
    'webp' => 'image/webp',
    _ => 'image/jpeg',
  };
}

enum ReceiptSource { camera, gallery }

/// Picks a receipt photo. Returns null if the user cancels.
abstract class ReceiptPicker {
  Future<ReceiptImage?> pick(ReceiptSource source);
}
