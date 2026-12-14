import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:spiphoto_app/service/outils/balance_blancs.dart';

/// Décode une photo embarquée en pixels RVBA, une seule fois par photo.
class PixelsPhotoService {
  static final Map<String, Future<PixelsPhoto>> _cache = {};

  static Future<PixelsPhoto> charger(String asset) =>
      _cache[asset] ??= _decoder(asset);

  static Future<PixelsPhoto> _decoder(String asset) async {
    final ByteData donnees = await rootBundle.load(asset);
    final ui.Codec codec =
        await ui.instantiateImageCodec(donnees.buffer.asUint8List());
    final ui.Image image = (await codec.getNextFrame()).image;
    final ByteData? rgba =
        await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    final PixelsPhoto pixels =
        PixelsPhoto(rgba!.buffer.asUint8List(), image.width, image.height);
    image.dispose();
    codec.dispose();
    return pixels;
  }
}
