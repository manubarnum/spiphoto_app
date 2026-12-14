import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:spiphoto_app/service/outils/balance_blancs.dart';
import 'package:spiphoto_app/service/outils/raw.dart';

/// Image uniforme de couleur (r, v, b) linéaire.
ImageLineaire uniforme(int l, int h, double r, double v, double b) {
  final ImageLineaire im = ImageLineaire.vide(l, h);
  for (int i = 0; i < l * h; i++) {
    im.rvb[i * 3] = r;
    im.rvb[i * 3 + 1] = v;
    im.rvb[i * 3 + 2] = b;
  }
  return im;
}

void main() {
  test('mosaïque RGGB', () {
    expect(canalBayer(0, 0), 0);
    expect(canalBayer(1, 0), 1);
    expect(canalBayer(0, 1), 1);
    expect(canalBayer(1, 1), 2);
    expect(canalBayer(4, 6), 0);
    expect(canalBayer(5, 7), 2);
    // Moitié de verts, un quart de rouges, un quart de bleus.
    final List<int> n = [0, 0, 0];
    for (int y = 0; y < 8; y++) {
      for (int x = 0; x < 8; x++) {
        n[canalBayer(x, y)]++;
      }
    }
    expect(n, [16, 32, 16]);
  });

  test('le capteur garde le canal de chaque photosite', () {
    final Mosaique m = capter(uniforme(4, 4, 0.2, 0.5, 0.8));
    expect(m.valeur(0, 0), closeTo(0.2, 1e-6));
    expect(m.valeur(1, 0), closeTo(0.5, 1e-6));
    expect(m.valeur(1, 1), closeTo(0.8, 1e-6));
    expect(partSaturee(m), 0);
  });

  test('exposition et saturation', () {
    // +1 IL : le bleu (0,8) déborde et s'écrête à 1.
    final Mosaique m = capter(uniforme(4, 4, 0.2, 0.5, 0.8), il: 1);
    expect(m.valeur(0, 0), closeTo(0.4, 1e-6));
    expect(m.valeur(1, 0), closeTo(1, 1e-6));
    expect(m.valeur(1, 1), 1);
    // Verts (la moitié) et bleus (un quart) saturés.
    expect(partSaturee(m), 0.75);
  });

  test('quantification', () {
    expect(niveaux(8), 256);
    expect(niveaux(14), 16384);
    expect(quantifier(0.5, 1), 1);
    expect(quantifier(0.3, 1), 0);
    expect(quantifier(0.5, 8), closeTo(128 / 255, 1e-9));
    expect(quantifier(1.4, 12), 1);
    expect(quantifier(0.001, 8), 0);
    expect(quantifier(0.001, 14), greaterThan(0));
  });

  test('dématriçage d\'une image uniforme : image identique', () {
    final ImageLineaire scene = uniforme(7, 5, 0.2, 0.5, 0.8);
    final Mosaique m = capter(scene);
    for (final ImageLineaire im in [
      dematricerVoisin(m),
      dematricerBilineaire(m),
    ]) {
      for (int i = 0; i < im.rvb.length; i++) {
        expect(im.rvb[i], closeTo(scene.rvb[i], 1e-6), reason: 'indice $i');
      }
    }
  });

  test('dématriçage bilinéaire : contour net → fausses couleurs', () {
    // Moitié gauche noire, moitié droite blanche (neutres).
    final ImageLineaire scene = ImageLineaire.vide(8, 8);
    for (int y = 0; y < 8; y++) {
      for (int x = 4; x < 8; x++) {
        scene.rvb.fillRange((y * 8 + x) * 3, (y * 8 + x) * 3 + 3, 1);
      }
    }
    final ImageLineaire im = dematricerBilineaire(capter(scene));
    // Loin du contour, toujours neutre.
    expect(im.canal(0, 3, 0), closeTo(im.canal(0, 3, 2), 1e-6));
    expect(im.canal(7, 3, 0), closeTo(im.canal(7, 3, 1), 1e-6));
    // Sur le contour, les canaux divergent : une couleur apparaît.
    bool couleur = false;
    for (int y = 1; y < 7; y++) {
      for (final int x in [3, 4]) {
        final double r = im.canal(x, y, 0);
        final double v = im.canal(x, y, 1);
        final double b = im.canal(x, y, 2);
        if ((r - v).abs() > 0.1 || (b - v).abs() > 0.1) couleur = true;
      }
    }
    expect(couleur, isTrue);
  });

  test('vue de la mosaïque', () {
    final Mosaique m = capter(uniforme(2, 2, 0.2, 0.5, 0.8));
    final ImageLineaire couleurs = mosaiqueVisible(m);
    expect(couleurs.canal(0, 0, 0), closeTo(0.2, 1e-6));
    expect(couleurs.canal(0, 0, 1), 0);
    expect(couleurs.canal(1, 1, 2), closeTo(0.8, 1e-6));
    final ImageLineaire gris = mosaiqueVisible(m, enGris: true);
    expect(gris.canal(1, 1, 0), closeTo(0.8, 1e-6));
  });

  test('gamma ∘ linéarisation ≈ identité', () {
    for (final double v in [0.0, 0.002, 0.04, 0.18, 0.5, 1.0]) {
      expect(decoderSrgb(encoderSrgb(v)), closeTo(v, 1e-9));
    }
    for (int i = 0; i < 256; i++) {
      expect(encoderSrgb(lineaire(i)) * 255, closeTo(i, 1e-6));
    }
    // Le gris moyen (18 %) s'affiche vers 118 sur 255.
    expect((encoderSrgb(0.18) * 255).round(), 118);
  });

  test('courbe tonale et pixels affichés', () {
    expect(courbeTonale(0.18, 0), closeTo(0.18, 1e-9));
    expect(courbeTonale(0.18, 1), closeTo(encoderSrgb(0.18), 1e-9));
    final Uint8List rgba = versRgba(uniforme(1, 1, 0.18, 1.5, 0));
    expect(rgba, [118, 255, 0, 255]);
    expect(versRgba(uniforme(1, 1, 0.18, 0.18, 0.18), force: 0)[0], 46);
  });

  test('depuis des pixels sRGB', () {
    final ImageLineaire im =
        ImageLineaire.depuisRgba(Uint8List.fromList([255, 128, 0, 255]), 1, 1);
    expect(im.canal(0, 0, 0), closeTo(1, 1e-6));
    expect(im.canal(0, 0, 1), closeTo(0.2158, 1e-3));
    expect(im.canal(0, 0, 2), 0);
  });

  test('balance des blancs et exposition', () {
    final ImageLineaire im = uniforme(1, 1, 0.2, 0.4, 0.1);
    final ImageLineaire b = appliquerBalance(im, const Rvb(2, 1, 4));
    expect(b.canal(0, 0, 0), closeTo(0.4, 1e-6));
    expect(b.canal(0, 0, 2), closeTo(0.4, 1e-6));
    expect(exposer(im, 2).canal(0, 0, 1), closeTo(1.6, 1e-6));
  });

  test('RAW contre JPEG : les ombres remontées', () {
    // Dégradé d'ombres très sombres (sous-exposées de 2 IL).
    final ImageLineaire ombres = ImageLineaire.vide(64, 2);
    for (int y = 0; y < 2; y++) {
      for (int x = 0; x < 64; x++) {
        final int i = (y * 64 + x) * 3;
        ombres.rvb.fillRange(i, i + 3, x / 64 * 0.01);
      }
    }
    // Le JPEG (8 bits, gamma) n'a plus qu'une vingtaine de niveaux dans
    // ces ombres ; le RAW (14 bits linéaires) les garde tous.
    final ImageLineaire jpeg = commeJpeg(ombres);
    final Set<double> niveauxJpeg = {
      for (int x = 0; x < 64; x++) jpeg.canal(x, 0, 1),
    };
    final Mosaique raw = capter(ombres, bits: 14);
    final Set<double> niveauxRaw = {
      for (int x = 0; x < 64; x++) raw.valeur(x, 0),
    };
    expect(niveauxJpeg.length, lessThan(30));
    expect(niveauxRaw.length, 64);
  });

  test('photosites sans filtre : gris, saturés en rouge', () {
    final ImageLineaire scene = uniforme(2, 1, 0.3, 0.3, 0.3);
    scene.rvb.fillRange(3, 6, 0.6);
    final ImageLineaire im = photositesGris(scene, 0);
    expect(im.canal(0, 0, 0), closeTo(0.3, 1e-6));
    expect(im.canal(0, 0, 2), closeTo(0.3, 1e-6));
    expect(partSatureeGris(scene, 0), 0);
    // +1 IL : le pixel à 0,6 sature.
    final ImageLineaire plus = photositesGris(scene, 1);
    expect(plus.canal(1, 0, 0), 1);
    expect(plus.canal(1, 0, 1), 0);
    expect(partSatureeGris(scene, 1), 0.5);
    expect(photositesGris(scene, 1, marquer: false).canal(1, 0, 1), 1);
  });

  test('dégradé des ombres : marches selon les bits', () {
    int marches(int bits) {
      final ImageLineaire d = degradeOmbres(bits);
      return {for (int x = 0; x < d.largeur; x++) d.canal(x, 0, 0)}.length;
    }

    expect(marches(8), 5);
    expect(marches(12), 65);
    expect(marches(14), 256);
    expect(degradeOmbres(14).canal(255, 0, 0), closeTo(1, 1e-3));
  });

  test('données brutes verdâtres, balance qui les neutralise', () {
    final ImageLineaire gris = uniforme(4, 4, 0.4, 0.4, 0.4);
    final ImageLineaire brut = dematricerBilineaire(capterBrut(gris));
    expect(brut.canal(1, 1, 1), greaterThan(brut.canal(1, 1, 0)));
    expect(brut.canal(1, 1, 1), greaterThan(brut.canal(1, 1, 2)));
    final Rvb m = multiplicateursBalance(lumiereExtraitsK);
    final ImageLineaire balance = appliquerBalance(brut, m);
    final double r = balance.canal(1, 1, 0);
    expect(balance.canal(1, 1, 1), closeTo(r, 1e-3));
    expect(balance.canal(1, 1, 2), closeTo(r, 1e-3));
    // Réglage trop bas (ampoule) : le gris bleuit.
    final ImageLineaire froid =
        appliquerBalance(brut, multiplicateursBalance(3200));
    expect(froid.canal(1, 1, 2), greaterThan(froid.canal(1, 1, 0)));
  });

  test('bruit du capteur : fixe, centré, plus fort en lumière', () {
    final ImageLineaire gris = uniforme(64, 64, 0.2, 0.2, 0.2);
    final ImageLineaire a = ajouterBruit(gris);
    final ImageLineaire b = ajouterBruit(gris);
    expect(a.rvb, b.rvb);
    double moyenne(ImageLineaire im) =>
        im.rvb.reduce((x, y) => x + y) / im.rvb.length;
    double ecart(ImageLineaire im) {
      final double m = moyenne(im);
      return sqrt(im.rvb.map((v) => (v - m) * (v - m)).reduce((x, y) => x + y) /
          im.rvb.length);
    }

    expect(moyenne(a), closeTo(0.2, 1e-3));
    final ImageLineaire sombre =
        ajouterBruit(uniforme(64, 64, 0.01, 0.01, 0.01));
    expect(ecart(a), greaterThan(ecart(sombre)));
    expect(ecart(a),
        closeTo(sqrt(bruitLecture * bruitLecture + bruitPhotons * 0.2), 3e-4));
  });

  test('RAW : 14 bits linéaires', () {
    final ImageLineaire im = commeRaw(uniforme(1, 1, 0.5, 0.00005, 1));
    expect(im.canal(0, 0, 0), closeTo(0.5, 1e-4));
    expect(im.canal(0, 0, 1), closeTo(1 / 16383, 1e-9));
    expect(im.canal(0, 0, 2), 1);
  });

  test('prise : le blanc de l\'extrait au blanc du JPEG', () {
    final ImageLineaire p = prise(uniforme(32, 32, 0.4, 0.4, 0.4), 0);
    final double m = p.rvb.reduce((x, y) => x + y) / p.rvb.length;
    expect(m, closeTo(0.2, 1e-3));
    // Sans correction, RAW et JPEG redonnent la scène.
    expect(developperRaw(p, 0).canal(3, 3, 0), closeTo(0.4, 0.01));
    expect(developperJpeg(p, 0).canal(3, 3, 0), closeTo(0.4, 0.01));
  });

  test('hautes lumières : le RAW se récupère, pas le JPEG', () {
    final ImageLineaire p =
        prise(uniforme(16, 16, 0.6, 0.6, 0.6), surExpositionIl);
    expect(partEcretee(p, jpeg: false), 0);
    expect(partEcretee(p, jpeg: true), 1);
    final double raw = developperRaw(p, -surExpositionIl).canal(5, 5, 1);
    final double jpeg = developperJpeg(p, -surExpositionIl).canal(5, 5, 1);
    expect(raw, closeTo(0.6, 0.01));
    expect(jpeg, closeTo(pow(2, -surExpositionIl), 0.01));
  });

  test('ombres : RAW et JPEG remontent tous deux', () {
    final ImageLineaire p =
        prise(uniforme(16, 16, 0.3, 0.3, 0.3), sousExpositionIl);
    double moyenne(ImageLineaire im) =>
        im.rvb.reduce((x, y) => x + y) / im.rvb.length;
    expect(moyenne(developperRaw(p, -sousExpositionIl)), closeTo(0.3, 0.01));
    expect(moyenne(developperJpeg(p, -sousExpositionIl)), closeTo(0.3, 0.01));
  });
}
