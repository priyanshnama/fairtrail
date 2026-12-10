import 'package:image_picker/image_picker.dart';

import 'receipt_image.dart';

class ImagePickerReceiptPicker implements ReceiptPicker {
  ImagePickerReceiptPicker([ImagePicker? picker])
    : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  @override
  Future<ReceiptImage?> pick(ReceiptSource source) async {
    // Downscale so uploads stay small (about 250-400 KB; the free storage
    // plan is 1 GB). Receipt text stays readable at this size.
    final file = await _picker.pickImage(
      source: source == ReceiptSource.camera
          ? ImageSource.camera
          : ImageSource.gallery,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 80,
    );
    if (file == null) return null;
    final name = file.name.toLowerCase();
    final dot = name.lastIndexOf('.');
    final ext = dot == -1 ? 'jpg' : name.substring(dot + 1);
    return ReceiptImage(
      bytes: await file.readAsBytes(),
      extension: const {'jpg', 'jpeg', 'png', 'heic', 'webp'}.contains(ext)
          ? (ext == 'jpeg' ? 'jpg' : ext)
          : 'jpg',
    );
  }
}
