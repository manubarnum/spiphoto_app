import 'package:flutter_test/flutter_test.dart';
import 'package:spiphoto_app/service/outils/exposition.dart';
import 'package:spiphoto_app/service/outils/profondeur_champ.dart';

int o(double f) => ouvertures.indexOf(f);

Focale focale(FormatCapteur format, double mm) =>
    format.focales.firstWhere((f) => f.mm == mm);

void main() {
  group('ouvertures exactes', () {
    test('√2 par IL, IL entiers exacts', () {
      expect(nombreOuvertureExact(o(1.4)), closeTo(1.4142, 1e-4));
      expect(nombreOuvertureExact(o(2)), closeTo(2, 1e-9));
      expect(nombreOuvertureExact(o(8)), closeTo(8, 1e-9));
      expect(nombreOuvertureExact(o(5.6)), closeTo(5.657, 1e-3));
      expect(nombreOuvertureExact(o(11)), closeTo(11.31, 1e-2));
    });

    test('proches des valeurs affichées', () {
      for (var i = 0; i < ouvertures.length; i++) {
        expect(nombreOuvertureExact(i),
            closeTo(ouvertures[i], 0.06 * ouvertures[i]),
            reason: 'f/${ouvertures[i]}');
      }
    });
  });

  group('formats et focales', () {
    test('cercle de confusion selon le format', () {
      expect(
          focale(FormatCapteur.pleinFormat, 50).cercle, closeTo(0.030, 1e-9));
      expect(focale(FormatCapteur.apsC, 50).cercle, closeTo(0.020, 1e-9));
      expect(focale(FormatCapteur.microQuatreTiers, 50).cercle,
          closeTo(0.015, 1e-9));
      // Module principal d'un téléphone : 6 mm ≈ 26 mm.
      expect(focale(FormatCapteur.smartphone, 6).cercle,
          closeTo(0.030 * 6 / 26, 1e-9));
    });

    test('départ : APS-C, 50 mm ; téléphone : module principal', () {
      expect(FormatCapteur.parDefaut, FormatCapteur.apsC);
      final apsC = FormatCapteur.apsC;
      expect(apsC.focales[apsC.focaleDeDepart].mm, 50);
      final tel = FormatCapteur.smartphone;
      expect(tel.focales[tel.focaleDeDepart].mm, 6);
    });

    test('changement de format à cadrage égal', () {
      // 50 mm plein format → APS-C : 35 mm (≈ 52,5 mm).
      final ff50 = focale(FormatCapteur.pleinFormat, 50);
      final apsC = FormatCapteur.apsC;
      expect(apsC.focales[apsC.focaleEquivalenteA(ff50)].mm, 35);
      // 24 mm plein format → téléphone : module principal (≈ 26 mm).
      final ff24 = focale(FormatCapteur.pleinFormat, 24);
      final tel = FormatCapteur.smartphone;
      expect(tel.focales[tel.focaleEquivalenteA(ff24)].mm, 6);
      // Téléphone principal → plein format : 28 mm (le plus proche de 26).
      final ff = FormatCapteur.pleinFormat;
      expect(
          ff.focales[ff.focaleEquivalenteA(focale(FormatCapteur.smartphone, 6))]
              .mm,
          28);
    });
  });

  group('hyperfocale', () {
    test('50 mm f/8 plein format : 10,47 m', () {
      // 50² / (8 × 0,030) + 50 = 10 466,7 mm
      expect(hyperfocale(focale(FormatCapteur.pleinFormat, 50), o(8)),
          closeTo(10.467, 1e-3));
    });

    test('téléphone 6 mm f/2 : 2,6 m', () {
      // 36 / (2 × 0,006923) + 6 = 2 606 mm
      expect(hyperfocale(focale(FormatCapteur.smartphone, 6), o(2)),
          closeTo(2.606, 1e-3));
    });

    test('diminue quand on ferme le diaphragme', () {
      final f = focale(FormatCapteur.apsC, 35);
      expect(hyperfocale(f, o(11)), lessThan(hyperfocale(f, o(5.6))));
    });
  });

  group('zoneNette', () {
    final ff50 = focale(FormatCapteur.pleinFormat, 50);

    test('50 mm f/8 plein format à 3 m : de 2,34 m à 4,19 m', () {
      final z = zoneNette(ff50, o(8), 3);
      expect(z.proche, closeTo(2.338, 1e-3));
      expect(z.lointain, closeTo(4.185, 1e-3));
      expect(z.total, closeTo(1.847, 1e-3));
      expect(z.avant, lessThan(z.arriere)); // plus de netteté derrière
      expect(z.jusquALInfini, isFalse);
    });

    test('mise au point à l\'hyperfocale : net de H/2 à l\'infini', () {
      final h = hyperfocale(ff50, o(8));
      final z = zoneNette(ff50, o(8), h);
      expect(z.proche, closeTo(h / 2, 1e-9));
      expect(z.jusquALInfini, isTrue);
      expect(z.total, double.infinity);
    });

    test('au-delà de l\'hyperfocale : net jusqu\'à l\'infini', () {
      final z = zoneNette(ff50, o(8), 20);
      expect(z.jusquALInfini, isTrue);
      expect(z.proche, lessThan(20));
    });

    test('plus ouvert, plus long, plus près : moins de profondeur', () {
      final ref = zoneNette(ff50, o(8), 3).total;
      expect(zoneNette(ff50, o(2.8), 3).total, lessThan(ref));
      expect(zoneNette(focale(FormatCapteur.pleinFormat, 85), o(8), 3).total,
          lessThan(ref));
      expect(zoneNette(ff50, o(8), 2).total, lessThan(ref));
    });

    test('à cadrage égal, un petit capteur donne plus de profondeur', () {
      final ff = zoneNette(focale(FormatCapteur.pleinFormat, 24), o(2), 2);
      final tel = zoneNette(focale(FormatCapteur.smartphone, 6), o(2), 2);
      expect(tel.total, greaterThan(ff.total));
    });

    test('distance inférieure à la focale : erreur', () {
      expect(() => zoneNette(ff50, o(8), 0.04), throwsArgumentError);
    });
  });

  group('distances', () {
    test('distance minimale : 8 fois la focale, au moins 25 cm', () {
      expect(distanceMinimale(focale(FormatCapteur.pleinFormat, 14)), 0.25);
      expect(distanceMinimale(focale(FormatCapteur.pleinFormat, 50)),
          closeTo(0.4, 1e-9));
      expect(distanceMinimale(focale(FormatCapteur.pleinFormat, 600)),
          closeTo(4.8, 1e-9));
    });

    test('crans suivant et précédent', () {
      expect(cranSuivant(3), 4);
      expect(cranSuivant(10.47), 15);
      expect(cranSuivant(100), isNull);
      expect(cranPrecedent(3), 2.5);
      expect(cranPrecedent(10.47), 10);
      expect(cranPrecedent(0.25), isNull);
      expect(cranPrecedent(0.5, minimum: 0.4), 0.4);
      expect(cranPrecedent(0.4, minimum: 0.4), isNull);
    });
  });
}
