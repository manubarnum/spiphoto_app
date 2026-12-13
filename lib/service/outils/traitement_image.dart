// Prise de vue : traitements d'image des simulations, en Dart pur (paquet
// image, aucun import Flutter), lancés dans un isolate par l'appelant.
//
// Les images de travail sont en RGB 8 bits (3 octets par pixel, ligne
// après ligne). Les effets suivent l'ordre de la chaîne d'un appareil :
// durée de pose (rafale moyennée), puis gain (exposition), puis grain
// (bruit amplifié par l'ISO).

import 'dart:math';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Une image du flux du viseur, copiée telle quelle (YUV 4:2:0, plans
/// séparés, dans l'orientation du capteur).
class ImageFlux {
  final int largeur;
  final int hauteur;
  final Uint8List y;
  final Uint8List u;
  final Uint8List v;

  /// Octets par ligne du plan Y, et des plans U et V.
  final int ligneY;
  final int ligneUV;

  /// Octets entre deux échantillons U (ou V) d'une même ligne : 1 pour des
  /// plans séparés, 2 pour des plans entrelacés (NV21).
  final int pasUV;

  const ImageFlux({
    required this.largeur,
    required this.hauteur,
    required this.y,
    required this.u,
    required this.v,
    required this.ligneY,
    required this.ligneUV,
    required this.pasUV,
  });
}

/// Image RGB 8 bits de travail.
class ImageRgb {
  final int largeur;
  final int hauteur;
  final Uint8List octets;

  ImageRgb(this.largeur, this.hauteur, this.octets)
      : assert(octets.length == largeur * hauteur * 3);

  img.Image versImage() => img.Image.fromBytes(
        width: largeur,
        height: hauteur,
        bytes: octets.buffer,
        bytesOffset: octets.offsetInBytes,
        numChannels: 3,
      );

  static ImageRgb depuisImage(img.Image image) {
    final img.Image rgb = image.numChannels == 3 && image.bitsPerChannel == 8
        ? image
        : image.convert(numChannels: 3, format: img.Format.uint8);
    return ImageRgb(rgb.width, rgb.height,
        Uint8List.fromList(rgb.getBytes(order: img.ChannelOrder.rgb)));
  }
}

int _octet(double v) => v < 0 ? 0 : (v > 255 ? 255 : v.round());

/// Moyenne des images [flux] (couleurs BT.601 plage réduite, comme la
/// caméra Android), dans l'orientation du capteur.
ImageRgb moyenneFlux(List<ImageFlux> flux) {
  if (flux.isEmpty) throw ArgumentError('Aucune image');
  final int l = flux.first.largeur, h = flux.first.hauteur;
  final Uint32List somme = Uint32List(l * h * 3);
  for (final f in flux) {
    if (f.largeur != l || f.hauteur != h) {
      throw ArgumentError('Images de tailles différentes');
    }
    int i = 0;
    for (int py = 0; py < h; py++) {
      final int ligne = py * f.ligneY;
      final int ligneC = (py >> 1) * f.ligneUV;
      for (int px = 0; px < l; px++) {
        final int c = ligneC + (px >> 1) * f.pasUV;
        final double yy = 1.164 * (f.y[ligne + px] - 16);
        final int u = f.u[c] - 128, v = f.v[c] - 128;
        somme[i++] += _octet(yy + 1.596 * v);
        somme[i++] += _octet(yy - 0.392 * u - 0.813 * v);
        somme[i++] += _octet(yy + 2.017 * u);
      }
    }
  }
  final int n = flux.length;
  final Uint8List moyenne = Uint8List(somme.length);
  for (int i = 0; i < somme.length; i++) {
    moyenne[i] = (somme[i] + (n >> 1)) ~/ n;
  }
  return ImageRgb(l, h, moyenne);
}

/// Copie tournée de [image] de [degres] (0, 90, 180 ou 270) dans le sens
/// des aiguilles d'une montre.
ImageRgb tourner(ImageRgb image, int degres) {
  final int l = image.largeur, h = image.hauteur;
  final Uint8List src = image.octets;
  switch (degres % 360) {
    case 0:
      return image;
    case 180:
      final Uint8List dst = Uint8List(src.length);
      for (int p = 0, q = (l * h - 1) * 3; p < src.length; p += 3, q -= 3) {
        dst[q] = src[p];
        dst[q + 1] = src[p + 1];
        dst[q + 2] = src[p + 2];
      }
      return ImageRgb(l, h, dst);
    case 90:
    case 270:
      final bool horaire = degres % 360 == 90;
      final Uint8List dst = Uint8List(src.length);
      // Nouvelle image : h de large, l de haut.
      for (int y = 0; y < h; y++) {
        for (int x = 0; x < l; x++) {
          final int nx = horaire ? h - 1 - y : y;
          final int ny = horaire ? x : l - 1 - x;
          final int p = (y * l + x) * 3, q = (ny * h + nx) * 3;
          dst[q] = src[p];
          dst[q + 1] = src[p + 1];
          dst[q + 2] = src[p + 2];
        }
      }
      return ImageRgb(h, l, dst);
    default:
      throw ArgumentError('Rotation non gérée : $degres');
  }
}

/// Luminances d'une miniature [l] × [h] de [image] (moyenne par bloc).
Float64List miniature(ImageRgb image, int l, int h) {
  final Float64List m = Float64List(l * h);
  final Uint32List n = Uint32List(l * h);
  for (int y = 0; y < image.hauteur; y += 2) {
    final int my = y * h ~/ image.hauteur;
    for (int x = 0; x < image.largeur; x += 2) {
      final int p = (y * image.largeur + x) * 3;
      final int i = my * l + x * l ~/ image.largeur;
      m[i] += 0.299 * image.octets[p] +
          0.587 * image.octets[p + 1] +
          0.114 * image.octets[p + 2];
      n[i]++;
    }
  }
  for (int i = 0; i < m.length; i++) {
    if (n[i] > 0) m[i] /= n[i];
  }
  return m;
}

/// Rotation (0, 90, 180, 270) qui remet [flux] dans le sens de [photo] :
/// parmi celles qui donnent la même orientation (portrait ou paysage),
/// celle dont la miniature ressemble le plus à celle de la photo. Plus sûr
/// que les conventions d'orientation du capteur et de l'appareil.
int rotationVers(ImageRgb flux, ImageRgb photo) {
  const int cote = 24;
  final bool photoPortrait = photo.hauteur > photo.largeur;
  final bool fluxPortrait = flux.hauteur > flux.largeur;
  final List<int> candidats =
      photoPortrait == fluxPortrait ? const [0, 180] : const [90, 270];
  final int l = photoPortrait ? cote * 3 ~/ 4 : cote;
  final int h = photoPortrait ? cote : cote * 3 ~/ 4;
  final Float64List cible = _normaliser(miniature(photo, l, h));
  int meilleure = candidats.first;
  double ecartMin = double.infinity;
  for (final r in candidats) {
    final Float64List m = _normaliser(miniature(tourner(flux, r), l, h));
    double ecart = 0;
    for (int i = 0; i < m.length; i++) {
      ecart += (m[i] - cible[i]) * (m[i] - cible[i]);
    }
    if (ecart < ecartMin) {
      ecartMin = ecart;
      meilleure = r;
    }
  }
  return meilleure;
}

// Centrée réduite : les écarts de luminosité entre flux et photo comptent
// moins que les formes.
Float64List _normaliser(Float64List m) {
  final double moyenne = m.reduce((a, b) => a + b) / m.length;
  double variance = 0;
  for (final v in m) {
    variance += (v - moyenne) * (v - moyenne);
  }
  final double ecartType = sqrt(variance / m.length);
  return Float64List.fromList(
      [for (final v in m) ecartType == 0 ? 0 : (v - moyenne) / ecartType]);
}

/// Table de correspondance d'un gain en lumière linéaire : chaque niveau
/// sRGB passe en linéaire, est multiplié par [gain], puis revient en sRGB
/// (écrêté à 255). Comme un temps de pose doublé, et non un simple
/// éclaircissement des niveaux affichés.
Uint8List tableGain(double gain) {
  double lineaire(double c) =>
      c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4).toDouble();
  double srgb(double l) =>
      l <= 0.0031308 ? 12.92 * l : 1.055 * pow(l, 1 / 2.4) - 0.055;
  return Uint8List.fromList([
    for (int i = 0; i < 256; i++)
      _octet(255 * srgb(min(1.0, lineaire(i / 255) * gain))),
  ]);
}

/// Applique [table] à chaque canal de [image], sur place.
void appliquerTable(ImageRgb image, Uint8List table) {
  final Uint8List o = image.octets;
  for (int i = 0; i < o.length; i++) {
    o[i] = table[o[i]];
  }
}

/// Ajoute un grain gaussien d'écart-type [ecartType] (niveaux de 0 à 1),
/// le même sur les trois canaux (grain de luminance), sur place. La
/// [graine] fixe le tirage : le grain ne « bouge » pas quand un autre
/// réglage change.
void ajouterGrain(ImageRgb image, double ecartType, {int graine = 1}) {
  if (ecartType <= 0) return;
  final Random alea = Random(graine);
  final double amplitude = 255 * ecartType;
  final Uint8List o = image.octets;
  double? reserve;
  for (int i = 0; i < o.length; i += 3) {
    // Box-Muller : deux tirages gaussiens par paire d'uniformes.
    double g;
    if (reserve != null) {
      g = reserve;
      reserve = null;
    } else {
      final double u1 = 1 - alea.nextDouble(), u2 = alea.nextDouble();
      final double r = sqrt(-2 * log(u1));
      g = r * cos(2 * pi * u2);
      reserve = r * sin(2 * pi * u2);
    }
    final double d = g * amplitude;
    o[i] = _octet(o[i] + d);
    o[i + 1] = _octet(o[i + 1] + d);
    o[i + 2] = _octet(o[i + 2] + d);
  }
}

/// Copie de [image] dont le plus grand côté vaut au plus [cote].
ImageRgb reduire(ImageRgb image, int cote) {
  final int grand = max(image.largeur, image.hauteur);
  if (grand <= cote) return image;
  final img.Image r = img.copyResize(
    image.versImage(),
    width: image.largeur >= image.hauteur ? cote : null,
    height: image.hauteur > image.largeur ? cote : null,
    interpolation: img.Interpolation.average,
  );
  return ImageRgb.depuisImage(r);
}

/// Photo JPEG décodée et redressée selon son EXIF, réduite à [cote].
ImageRgb decoderPhoto(Uint8List jpeg, {int? cote}) {
  final img.Image? image = img.decodeJpg(jpeg);
  if (image == null) throw const FormatException('JPEG illisible');
  final ImageRgb rgb = ImageRgb.depuisImage(img.bakeOrientation(image));
  return cote == null ? rgb : reduire(rgb, cote);
}
