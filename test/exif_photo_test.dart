import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:spiphoto_app/service/outils/exif_photo.dart';

// Petite photo JPEG portant les EXIF d'un téléphone.
Uint8List jpegAvecExif({bool reglages = true}) {
  final photo = img.Image(width: 8, height: 8);
  if (reglages) {
    photo.exif.exifIfd['FNumber'] = img.IfdValueRational(18, 10);
    photo.exif.exifIfd['ExposureTime'] = img.IfdValueRational(1, 125);
    photo.exif.exifIfd['ISOSpeed'] = img.IfdValueShort(250);
  }
  photo.exif.imageIfd['Make'] = 'Xiaomi';
  return img.encodeJpg(photo);
}

void main() {
  test('lit ouverture, durée et ISO', () {
    final r = reglagesDepuisJpeg(jpegAvecExif());
    expect(r, isNotNull);
    expect(r!.ouverture, closeTo(1.8, 1e-9));
    expect(r.duree, closeTo(1 / 125, 1e-9));
    expect(r.iso, 250);
  });

  test('EXIF sans réglages : null', () {
    expect(reglagesDepuisJpeg(jpegAvecExif(reglages: false)), isNull);
  });

  test('pas un JPEG : null', () {
    expect(reglagesDepuisJpeg(Uint8List.fromList([1, 2, 3])), isNull);
  });
}
