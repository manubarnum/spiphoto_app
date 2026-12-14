import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:spiphoto_app/service/outils/balance_blancs.dart';

void main() {
  test('mireds ↔ kelvins', () {
    expect(mireds(5000), 200);
    expect(kelvinsDepuisMireds(200), 5000);
    expect(kelvinsDepuisMireds(mireds(3200)), closeTo(3200, 1e-9));
  });

  test('couleur des lumières : chaude en bas, froide en haut', () {
    for (final double k in [1900, 2500, 3200, 4000, 5500, 6500, 7500, 10000]) {
      final Rvb c = couleurDeLumiere(k);
      expect(c.luminance, closeTo(1, 1e-9), reason: '$k K');
      expect(c.r > 0 && c.v > 0 && c.b > 0, isTrue, reason: '$k K');
    }
    expect(couleurDeLumiere(3200).r / couleurDeLumiere(3200).b, greaterThan(2));
    // Vers 6 500 K, lumière du jour proche du blanc D65.
    final Rvb d65 = couleurDeLumiere(6500);
    expect(d65.r / d65.v, closeTo(1, 0.1));
    expect(d65.b / d65.v, closeTo(1, 0.1));
    // Plus chaud = plus de rouge relatif, monotone.
    double rb(double k) => couleurDeLumiere(k).r / couleurDeLumiere(k).b;
    for (double k = 1900; k < 10000; k += 100) {
      expect(rb(k), greaterThan(rb(k + 100)), reason: '$k K');
    }
  });

  test('coefficients : scène = réglage → neutre', () {
    final Rvb m = coefficients(5500, 5500);
    expect(m.r, closeTo(1, 1e-9));
    expect(m.v, closeTo(1, 1e-9));
    expect(m.b, closeTo(1, 1e-9));
    final Rvb n =
        coefficients(4000, 4000, teinteScene: 0.5, teinteReglage: 0.5);
    expect(n.r, closeTo(1, 1e-9));
    expect(n.b, closeTo(1, 1e-9));
  });

  test('coefficients : réglage trop bas → bleu, trop haut → orange', () {
    final Rvb bleu = coefficients(5500, 3200);
    expect(bleu.b, greaterThan(bleu.r));
    final Rvb orange = coefficients(3200, 5500);
    expect(orange.r, greaterThan(orange.b));
    expect(bleu.luminance, closeTo(1, 1e-9));
  });

  test('teinte : néon vert, corrigé par une teinte magenta', () {
    final Rvb neon = coefficients(4000, 4000, teinteScene: Lumiere.neon.teinte);
    expect(neon.v, greaterThan(neon.r));
    expect(neon.v, greaterThan(neon.b));
  });

  test('matrice du filtre', () {
    final List<double> m = matriceCouleur(Rvb.neutre);
    expect(m.length, 20);
    expect([m[0], m[6], m[12], m[18]], [1, 1, 1, 1]);
    final List<double> bleu = matriceCouleur(coefficients(5500, 3200));
    expect(bleu[12], greaterThan(bleu[0]));
    // Borné même aux extrêmes.
    for (final double v in matriceCouleur(coefficients(10000, 1900))) {
      expect(v, inInclusiveRange(0, 4));
    }
  });

  test('dominante et écart en mireds', () {
    expect(dominante(5500, 3200), Dominante.bleue);
    expect(dominante(3200, 5500), Dominante.orange);
    expect(dominante(5500, 5600), Dominante.neutre);
    expect(ecartMireds(5500, 3200), closeTo(312.5 - 181.8, 0.1));
  });

  test('curseur linéaire en mireds', () {
    expect(curseurDepuisKelvin(kelvinMin), 0);
    expect(curseurDepuisKelvin(kelvinMax), closeTo(1, 1e-9));
    expect(kelvinDepuisCurseur(0), kelvinMin);
    expect(kelvinDepuisCurseur(1), kelvinMax);
    expect(kelvinDepuisCurseur(curseurDepuisKelvin(5500)), 5500);
    // Le milieu du curseur est bien plus près du chaud que du froid.
    expect(kelvinDepuisCurseur(0.5), lessThan(4000));
  });

  test('défi : lumières cachées dans la plage, loin du départ', () {
    final Random hasard = Random(42);
    final Set<double> vues = {};
    for (int i = 0; i < 500; i++) {
      final double k = lumiereCachee(hasard);
      expect(k, inInclusiveRange(defiMinK, defiMaxK));
      expect(k % 50, 0);
      expect(
          ecartMireds(k, departDefi).abs(), greaterThanOrEqualTo(ecartMinDefi));
      vues.add(k);
    }
    // Des lumières chaudes comme froides.
    expect(vues.any((k) => k < 3500), isTrue);
    expect(vues.any((k) => k > 6500), isTrue);
  });

  test('défi : écart et score', () {
    expect(ecartManche(5000, 4000), 50);
    expect(ecartManche(4000, 5000), 50);
    expect(scoreDefi([10, 20, 0, 5, 15]), 10);
    expect(scoreDefi([]), 0);
    expect(niveauDefi(3), NiveauDefi.excellent);
    expect(niveauDefi(7), NiveauDefi.tresBien);
    expect(niveauDefi(15), NiveauDefi.bien);
    expect(niveauDefi(40), NiveauDefi.aTravailler);
  });
}
