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

// ── Flou de l'arrière-plan ─────────────────────────────────────────────────

/// Masque du sujet : pour chaque pixel, confiance de 0 (arrière-plan) à 1
/// (sujet), ligne après ligne.
class MasqueSujet {
  final int largeur;
  final int hauteur;
  final Float32List valeurs;

  MasqueSujet(this.largeur, this.hauteur, this.valeurs)
      : assert(valeurs.length == largeur * hauteur);

  /// Part de l'image occupée par le sujet (confiance > 0,5).
  double get partSujet {
    int n = 0;
    for (final v in valeurs) {
      if (v > 0.5) n++;
    }
    return n / valeurs.length;
  }

  /// Confiance au point ([u], [v]) en coordonnées relatives (0 à 1),
  /// interpolée entre les quatre pixels voisins.
  double a(double u, double v) {
    final double x = (u * largeur - 0.5).clamp(0, largeur - 1).toDouble();
    final double y = (v * hauteur - 0.5).clamp(0, hauteur - 1).toDouble();
    final int x0 = x.floor(), y0 = y.floor();
    final int x1 = min(x0 + 1, largeur - 1), y1 = min(y0 + 1, hauteur - 1);
    final double fx = x - x0, fy = y - y0;
    final double haut =
        valeurs[y0 * largeur + x0] * (1 - fx) + valeurs[y0 * largeur + x1] * fx;
    final double bas =
        valeurs[y1 * largeur + x0] * (1 - fx) + valeurs[y1 * largeur + x1] * fx;
    return haut * (1 - fy) + bas * fy;
  }

  /// Copie adoucie (flou boîte de [rayon] pixels du masque) : transition
  /// progressive entre sujet et arrière-plan, sans liseré.
  MasqueSujet adouci(int rayon) {
    if (rayon <= 0) return this;
    final Float32List tampon = Float32List(valeurs.length);
    final Float32List sortie = Float32List.fromList(valeurs);
    _boiteFloat(sortie, tampon, largeur, hauteur, rayon, horizontal: true);
    _boiteFloat(tampon, sortie, largeur, hauteur, rayon, horizontal: false);
    return MasqueSujet(largeur, hauteur, sortie);
  }
}

void _boiteFloat(Float32List src, Float32List dst, int l, int h, int r,
    {required bool horizontal}) {
  final int lignes = horizontal ? h : l, n = horizontal ? l : h;
  final int pas = horizontal ? 1 : l;
  for (int ligne = 0; ligne < lignes; ligne++) {
    final int debut = horizontal ? ligne * l : ligne;
    double somme = 0;
    for (int k = -r; k <= r; k++) {
      somme += src[debut + k.clamp(0, n - 1) * pas];
    }
    for (int i = 0; i < n; i++) {
      dst[debut + i * pas] = somme / (2 * r + 1);
      somme += src[debut + min(i + r + 1, n - 1) * pas] -
          src[debut + max(i - r, 0) * pas];
    }
  }
}

// Une passe de flou boîte de rayon [r] sur les trois canaux, de [src] vers
// [dst], horizontale ou verticale. Bords prolongés.
void _boite(Uint8List src, Uint8List dst, int l, int h, int r,
    {required bool horizontal}) {
  final int lignes = horizontal ? h : l, n = horizontal ? l : h;
  final int pas = (horizontal ? 1 : l) * 3;
  final int taille = 2 * r + 1;
  for (int ligne = 0; ligne < lignes; ligne++) {
    final int debut = (horizontal ? ligne * l : ligne) * 3;
    for (int c = 0; c < 3; c++) {
      int somme = 0;
      for (int k = -r; k <= r; k++) {
        somme += src[debut + k.clamp(0, n - 1) * pas + c];
      }
      for (int i = 0; i < n; i++) {
        dst[debut + i * pas + c] = (somme + (taille >> 1)) ~/ taille;
        somme += src[debut + min(i + r + 1, n - 1) * pas + c] -
            src[debut + max(i - r, 0) * pas + c];
      }
    }
  }
}

/// Copie floutée de [image] : trois passes de flou boîte, proches d'un flou
/// gaussien d'écart-type [rayon] / 2, en temps indépendant du rayon.
ImageRgb flouter(ImageRgb image, double rayon) {
  final int r = (rayon / 2).round();
  if (r <= 0) return image;
  final int l = image.largeur, h = image.hauteur;
  final Uint8List a = Uint8List.fromList(image.octets);
  final Uint8List b = Uint8List(a.length);
  for (int passe = 0; passe < 3; passe++) {
    _boite(a, b, l, h, r, horizontal: true);
    _boite(b, a, l, h, r, horizontal: false);
  }
  return ImageRgb(l, h, a);
}

/// [nette] là où [masque] voit le sujet, [floue] ailleurs, avec une
/// transition progressive. Les deux images ont la même taille ; le masque
/// peut être plus petit (il est agrandi).
ImageRgb composer(ImageRgb nette, ImageRgb floue, MasqueSujet masque) {
  final int l = nette.largeur, h = nette.hauteur;
  final Uint8List o = Uint8List(nette.octets.length);
  for (int y = 0; y < h; y++) {
    final double v = (y + 0.5) / h;
    for (int x = 0; x < l; x++) {
      final double m = masque.a((x + 0.5) / l, v).clamp(0.0, 1.0);
      final int p = (y * l + x) * 3;
      for (int c = 0; c < 3; c++) {
        o[p + c] =
            (nette.octets[p + c] * m + floue.octets[p + c] * (1 - m)).round();
      }
    }
  }
  return ImageRgb(l, h, o);
}

/// Flou de l'arrière-plan de [image] : rayon [rayonRelatif] × grand côté,
/// sujet gardé net selon [masque] (adouci). Inchangée sans flou.
ImageRgb flouterArrierePlan(
    ImageRgb image, MasqueSujet masque, double rayonRelatif) {
  final double rayon = rayonRelatif * max(image.largeur, image.hauteur);
  if (rayon < 1) return image;
  // Bord adouci sur environ 1 % du grand côté du masque.
  final MasqueSujet doux = masque
      .adouci(max(1, (0.01 * max(masque.largeur, masque.hauteur)).round()));
  return composer(image, flouter(image, rayon), doux);
}
