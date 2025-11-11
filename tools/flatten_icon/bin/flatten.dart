import 'dart:io';
import 'package:image/image.dart';

void main(List<String> args) async {
  if (args.length < 1) {
    print('Usage: dart run bin/flatten.dart <image1> [image2 ...]');
    return;
  }

  for (final path in args) {
    final file = File(path);
    if (!file.existsSync()) {
      print('File not found: $path');
      continue;
    }
    try {
      final bytes = file.readAsBytesSync();
      final img = decodeImage(bytes);
      if (img == null) {
        print('Unable to decode image: $path');
        continue;
      }
      // Create white background
      final background = Image(img.width, img.height);
      fill(background, getColor(255, 255, 255));
      // Composite original over white background
      compositeImage(background, img);
      final outBytes = encodePng(background);
      file.writeAsBytesSync(outBytes);
      print('Flattened: $path');
    } catch (e) {
      print('Error processing $path: $e');
    }
  }
}
