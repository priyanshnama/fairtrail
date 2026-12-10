import 'dart:typed_data';

import 'package:share_plus/share_plus.dart';

/// Hands the finished PDF to the OS share sheet (save to Files, Drive, email).
abstract class PdfSharer {
  Future<void> share(Uint8List bytes, String fileName);
}

class SharePlusPdfSharer implements PdfSharer {
  const SharePlusPdfSharer();

  @override
  Future<void> share(Uint8List bytes, String fileName) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(bytes, mimeType: 'application/pdf')],
        fileNameOverrides: [fileName],
        subject: 'Fairtrail expense record',
      ),
    );
  }
}
