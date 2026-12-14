// Du capteur à l'image : simulation pure (aucun import Flutter) de ce que
// fait un appareil entre les photosites et le fichier JPEG.
//
// On part d'un extrait sRGB 8 bits, ramené en lumière linéaire : c'est la
// « scène ». Le capteur n'en garde qu'un canal par photosite (mosaïque de
// Bayer RGGB), écrête ce qui dépasse sa capacité et quantifie sur 8, 12 ou
// 14 bits. Le dématriçage reconstitue les deux canaux manquants ; la
// balance des blancs multiplie les canaux ; la courbe tonale (gamma sRGB)
// rend l'image lisible à l'écran.
//
// Valeurs linéaires de 0 (noir) à 1 (saturation du photosite).

import 'dart:math';
import 'dart:typed_data';

import 'package:spiphoto_app/service/outils/balance_blancs.dart';

/// sRGB 8 bits → linéaire, précalculé.
final Float64List _tableLineaire =
    Float64List.fromList([for (int i = 0; i < 256; i++) lineaire(i)]);

/// Linéaire (0 à 1) → sRGB (0 à 1) : la courbe gamma standard.
double encoderSrgb(double v) {
  final double c = v.clamp(0.0, 1.0);
  return c <= 0.0031308 ? c * 12.92 : 1.055 * pow(c, 1 / 2.4) - 0.055;
}

/// sRGB (0 à 1) → linéaire : l'inverse d'[encoderSrgb].
double decoderSrgb(double v) {
  final double c = v.clamp(0.0, 1.0);
  return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4).toDouble();
}

/// Image en lumière linéaire, trois canaux par pixel (R, V, B) ligne par
/// ligne.
class ImageLineaire {
  final int largeur;
  final int hauteur;
  final Float32List rvb;

  ImageLineaire(this.largeur, this.hauteur, this.rvb)
      : assert(rvb.length == largeur * hauteur * 3);

  ImageLineaire.vide(this.largeur, this.hauteur)
      : rvb = Float32List(largeur * hauteur * 3);

  /// Depuis des pixels RVBA 8 bits sRGB (photo décodée).
  factory ImageLineaire.depuisRgba(Uint8List rgba, int largeur, int hauteur) {
    final ImageLineaire im = ImageLineaire.vide(largeur, hauteur);
    for (int i = 0; i < largeur * hauteur; i++) {
      im.rvb[i * 3] = _tableLineaire[rgba[i * 4]];
      im.rvb[i * 3 + 1] = _tableLineaire[rgba[i * 4 + 1]];
      im.rvb[i * 3 + 2] = _tableLineaire[rgba[i * 4 + 2]];
    }
    return im;
  }

  double canal(int x, int y, int c) => rvb[(y * largeur + x) * 3 + c];
}

/// Canal d'un photosite dans une mosaïque RGGB : 0 rouge, 1 vert, 2 bleu.
/// Lignes paires R V R V…, lignes impaires V B V B…
int canalBayer(int x, int y) =>
    y.isEven ? (x.isEven ? 0 : 1) : (x.isEven ? 1 : 2);

/// Valeurs brutes du capteur : un nombre par photosite, de 0 à 1.
class Mosaique {
  final int largeur;
  final int hauteur;
  final Float32List valeurs;

  Mosaique(this.largeur, this.hauteur, this.valeurs)
      : assert(valeurs.length == largeur * hauteur);

  double valeur(int x, int y) => valeurs[y * largeur + x];
}

/// Quantifie [v] (0 à 1) sur [bits] bits : 2^bits niveaux.
double quantifier(double v, int bits) {
  final int max = (1 << bits) - 1;
  return (v.clamp(0.0, 1.0) * max).round() / max;
}

/// Nombre de niveaux d'un codage sur [bits] bits.
int niveaux(int bits) => 1 << bits;

/// Ce que mesure le capteur : la scène multipliée par 2^[il] (exposition),
/// un seul canal par photosite (RGGB), écrêtée à 1 (photosite plein) et
/// quantifiée sur [bits] bits si non null.
Mosaique capter(ImageLineaire scene, {double il = 0, int? bits}) {
  final double gain = pow(2, il).toDouble();
  final Float32List v = Float32List(scene.largeur * scene.hauteur);
  for (int y = 0; y < scene.hauteur; y++) {
    for (int x = 0; x < scene.largeur; x++) {
      final double s = min(scene.canal(x, y, canalBayer(x, y)) * gain, 1.0);
      v[y * scene.largeur + x] = bits == null ? s : quantifier(s, bits);
    }
  }
  return Mosaique(scene.largeur, scene.hauteur, v);
}

/// Part des photosites saturés (de 0 à 1).
double partSaturee(Mosaique m) {
  int n = 0;
  for (final double v in m.valeurs) {
    if (v >= 1) n++;
  }
  return n / m.valeurs.length;
}

/// La mosaïque vue telle quelle : chaque photosite affiché dans sa couleur
/// (les deux autres canaux à 0), ou en gris si [enGris].
ImageLineaire mosaiqueVisible(Mosaique m, {bool enGris = false}) {
  final ImageLineaire im = ImageLineaire.vide(m.largeur, m.hauteur);
  for (int y = 0; y < m.hauteur; y++) {
    for (int x = 0; x < m.largeur; x++) {
      final double v = m.valeur(x, y);
      final int i = (y * m.largeur + x) * 3;
      if (enGris) {
        im.rvb[i] = v;
        im.rvb[i + 1] = v;
        im.rvb[i + 2] = v;
      } else {
        im.rvb[i + canalBayer(x, y)] = v;
      }
    }
  }
  return im;
}

/// Dématriçage au plus proche voisin : chaque bloc 2 × 2 (R, V, V, B)
/// donne une seule couleur, recopiée sur ses quatre pixels (le vert est la
/// moyenne des deux).
ImageLineaire dematricerVoisin(Mosaique m) {
  assert(m.largeur >= 2 && m.hauteur >= 2);
  final ImageLineaire im = ImageLineaire.vide(m.largeur, m.hauteur);
  // Début (pair) du bloc d'un pixel ; une dernière colonne ou ligne
  // impaire reprend le bloc précédent, pour garder l'alignement RGGB.
  int bloc(int c, int taille) {
    final int c0 = c - c % 2;
    return c0 + 1 < taille ? c0 : c0 - 2;
  }

  for (int y = 0; y < m.hauteur; y++) {
    for (int x = 0; x < m.largeur; x++) {
      final int x0 = bloc(x, m.largeur);
      final int y0 = bloc(y, m.hauteur);
      final int i = (y * m.largeur + x) * 3;
      im.rvb[i] = m.valeur(x0, y0);
      im.rvb[i + 1] = (m.valeur(x0 + 1, y0) + m.valeur(x0, y0 + 1)) / 2;
      im.rvb[i + 2] = m.valeur(x0 + 1, y0 + 1);
    }
  }
  return im;
}

/// Dématriçage bilinéaire : chaque canal manquant est la moyenne des
/// photosites voisins de ce canal (3 × 3, les plus proches comptant
/// double) ; aux bords, seulement les voisins présents.
ImageLineaire dematricerBilineaire(Mosaique m) {
  final ImageLineaire im = ImageLineaire.vide(m.largeur, m.hauteur);
  final Float64List somme = Float64List(3);
  final Float64List poids = Float64List(3);
  for (int y = 0; y < m.hauteur; y++) {
    for (int x = 0; x < m.largeur; x++) {
      somme.fillRange(0, 3, 0);
      poids.fillRange(0, 3, 0);
      for (int dy = -1; dy <= 1; dy++) {
        final int yy = y + dy;
        if (yy < 0 || yy >= m.hauteur) continue;
        for (int dx = -1; dx <= 1; dx++) {
          final int xx = x + dx;
          if (xx < 0 || xx >= m.largeur) continue;
          // Poids 4 au centre, 2 sur les côtés, 1 en diagonale.
          final double p = (dx == 0 ? 2 : 1) * (dy == 0 ? 2 : 1).toDouble();
          final int c = canalBayer(xx, yy);
          somme[c] += m.valeur(xx, yy) * p;
          poids[c] += p;
        }
      }
      final int i = (y * m.largeur + x) * 3;
      final int propre = canalBayer(x, y);
      for (int c = 0; c < 3; c++) {
        // Le canal mesuré garde sa valeur.
        im.rvb[i + c] = c == propre ? m.valeur(x, y) : somme[c] / poids[c];
      }
    }
  }
  return im;
}

/// Balance des blancs : chaque canal multiplié (données linéaires).
ImageLineaire appliquerBalance(ImageLineaire im, Rvb m) {
  final ImageLineaire r = ImageLineaire.vide(im.largeur, im.hauteur);
  for (int i = 0; i < im.rvb.length; i += 3) {
    r.rvb[i] = im.rvb[i] * m.r;
    r.rvb[i + 1] = im.rvb[i + 1] * m.v;
    r.rvb[i + 2] = im.rvb[i + 2] * m.b;
  }
  return r;
}

/// Exposition : toutes les valeurs multipliées par 2^[il] (sans écrêter :
/// l'affichage s'en charge).
ImageLineaire exposer(ImageLineaire im, double il) {
  final double gain = pow(2, il).toDouble();
  final ImageLineaire r = ImageLineaire.vide(im.largeur, im.hauteur);
  for (int i = 0; i < im.rvb.length; i++) {
    r.rvb[i] = im.rvb[i] * gain;
  }
  return r;
}

/// Ce que garde un JPEG : chaque canal encodé en sRGB sur 8 bits, puis
/// relu en linéaire (pour pouvoir le retraiter comme le RAW).
ImageLineaire commeJpeg(ImageLineaire im) {
  final ImageLineaire r = ImageLineaire.vide(im.largeur, im.hauteur);
  for (int i = 0; i < im.rvb.length; i++) {
    r.rvb[i] = decoderSrgb(quantifier(encoderSrgb(im.rvb[i]), 8));
  }
  return r;
}

/// Courbe tonale de force [force] : 0 = aucune (valeurs linéaires telles
/// quelles, image sombre et terne), 1 = gamma sRGB complet.
double courbeTonale(double v, double force) {
  final double c = v.clamp(0.0, 1.0);
  return c + (encoderSrgb(c) - c) * force.clamp(0.0, 1.0);
}

/// Pixels RVBA 8 bits à afficher : courbe tonale de force [force] (1 =
/// sRGB, comme un JPEG), valeurs écrêtées.
Uint8List versRgba(ImageLineaire im, {double force = 1}) {
  final Uint8List rgba = Uint8List(im.largeur * im.hauteur * 4);
  // Table de 4 096 entrées : assez fine pour l'œil, bien plus rapide.
  const int n = 4096;
  final Uint8List table = Uint8List.fromList([
    for (int i = 0; i < n; i++)
      (courbeTonale(i / (n - 1), force) * 255).round(),
  ]);
  for (int p = 0; p < im.largeur * im.hauteur; p++) {
    for (int c = 0; c < 3; c++) {
      final double v = im.rvb[p * 3 + c].clamp(0.0, 1.0);
      rgba[p * 4 + c] = table[(v * (n - 1)).round()];
    }
    rgba[p * 4 + 3] = 255;
  }
  return rgba;
}

/// Luminance linéaire d'un pixel de la scène.
double _luminance(ImageLineaire im, int p) =>
    0.2126 * im.rvb[p * 3] +
    0.7152 * im.rvb[p * 3 + 1] +
    0.0722 * im.rvb[p * 3 + 2];

/// Ce que comptent des photosites sans filtre de couleur : la luminance
/// de la scène exposée de [il] IL, écrêtée à 1, en gris ; les photosites
/// saturés en rouge si [marquer].
ImageLineaire photositesGris(ImageLineaire scene, double il,
    {bool marquer = true}) {
  final double gain = pow(2, il).toDouble();
  final ImageLineaire im = ImageLineaire.vide(scene.largeur, scene.hauteur);
  for (int p = 0; p < scene.largeur * scene.hauteur; p++) {
    final double v = _luminance(scene, p) * gain;
    if (marquer && v >= 1) {
      im.rvb[p * 3] = 1;
    } else {
      im.rvb.fillRange(p * 3, p * 3 + 3, min(v, 1.0));
    }
  }
  return im;
}

/// Part des photosites sans filtre saturés à [il] IL (de 0 à 1).
double partSatureeGris(ImageLineaire scene, double il) {
  final double gain = pow(2, il).toDouble();
  int n = 0;
  for (int p = 0; p < scene.largeur * scene.hauteur; p++) {
    if (_luminance(scene, p) * gain >= 1) n++;
  }
  return n / (scene.largeur * scene.hauteur);
}

/// Dégradé des ombres codé sur [bits] bits linéaires : de 0 au 1/64 de la
/// plage, quantifié, puis éclairci 64 fois pour l'écran. Une ligne de
/// [largeur] pixels.
ImageLineaire degradeOmbres(int bits, {int largeur = 256}) {
  final ImageLineaire im = ImageLineaire.vide(largeur, 1);
  for (int x = 0; x < largeur; x++) {
    final double v = quantifier(x / (largeur - 1) / 64, bits) * 64;
    im.rvb.fillRange(x * 3, x * 3 + 3, v);
  }
  return im;
}

/// Sensibilité relative des photosites rouges, verts et bleus à une lumière
/// du jour (valeurs typiques d'un capteur) : les données brutes d'un RAW
/// sont verdâtres.
const Rvb sensibiliteCapteur = Rvb(0.5, 1, 0.65);

/// Température supposée de la lumière des extraits.
const double lumiereExtraitsK = 5500;

/// Ce que mesure un vrai capteur : la scène vue à travers sa sensibilité.
Mosaique capterBrut(ImageLineaire scene) =>
    capter(appliquerBalance(scene, sensibiliteCapteur));

/// Multiplicateurs de la balance des blancs d'un appareil réglé sur
/// [reglageK] : compenser la sensibilité du capteur (le vert à 1, comme
/// dans un RAW), puis l'écart entre la lumière des extraits et le réglage.
Rvb multiplicateursBalance(double reglageK) {
  final Rvb c = coefficients(lumiereExtraitsK, reglageK);
  return Rvb(
    c.r / sensibiliteCapteur.r,
    c.v / sensibiliteCapteur.v,
    c.b / sensibiliteCapteur.b,
  );
}
