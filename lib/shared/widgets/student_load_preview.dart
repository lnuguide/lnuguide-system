import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:pdfrx/pdfrx.dart';

class StudentLoadPreview extends StatelessWidget {
  const StudentLoadPreview({
    super.key,
    required this.bytes,
    required this.fileName,
  });
  final Uint8List bytes;
  final String fileName;

  @override
  Widget build(BuildContext context) {
    if (fileName.toLowerCase().endsWith('.pdf')) {
      return SizedBox(
        height: 500,
        child: PdfViewer.data(
          bytes,
          key: ObjectKey(bytes),
          sourceName: fileName,
          params: PdfViewerParams(
            errorBannerBuilder: (_, _, _, _) => const Center(
              child: Text(
                'This PDF could not be displayed. Choose a readable document.',
              ),
            ),
          ),
        ),
      );
    }
    return Image.memory(
      bytes,
      fit: BoxFit.contain,
      errorBuilder: (_, _, _) =>
          const Text('This image could not be displayed.'),
    );
  }
}
