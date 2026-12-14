import 'package:flutter_test/flutter_test.dart';
import 'package:spiphoto_app/service/outils/capteurs.dart';
import 'package:spiphoto_app/service/outils/profondeur_champ.dart';

void main() {
  test('focales équivalentes', () {
    expect(focaleEquivalente(50, Capteur.apsC), 75);
    expect(focaleEquivalente(25, Capteur.microQuatreTiers), 50);
    expect(focaleEquivalente(50, Capteur.apsCCanon), closeTo(80, 1e-9));
    expect(focaleEquivalente(35, Capteur.pleinFormat), 35);
    expect(focalePourEquivalente(75, Capteur.apsC), 50);
  });

  test('coefficients annoncés proches de ceux des dimensions', () {
    for (final c in Capteur.values) {
      final double calcule = diagonalePleinFormat / c.diagonale;
      expect(calcule / c.coefficient, closeTo(1, 0.03), reason: c.name);
    }
  });

  test('angle de champ du 50 mm plein format', () {
    final a = angleDeChamp(50, Capteur.pleinFormat);
    expect(a.diagonal, closeTo(46.8, 0.05));
    expect(a.horizontal, closeTo(39.6, 0.05));
    expect(a.vertical, closeTo(27.0, 0.05));
  });

  test('angle de champ : plus court ou plus petit capteur', () {
    expect(angleDeChamp(24, Capteur.pleinFormat).diagonal, closeTo(84.1, 0.1));
    expect(angleDeChamp(50, Capteur.apsC).diagonal,
        lessThan(angleDeChamp(50, Capteur.pleinFormat).diagonal));
    expect(() => angleDeChamp(0, Capteur.apsC), throwsArgumentError);
  });

  test('ouverture équivalente', () {
    final double f28 = nombreOuvertureExact(6); // f/2.8
    expect(ouvertureEquivalente(f28, Capteur.microQuatreTiers),
        closeTo(nombreOuvertureExact(12), 1e-9)); // f/5.6
    expect(ouvertureEquivalente(2, Capteur.pleinFormat), 2);
  });

  test('crans de focale', () {
    expect(Capteur.apsC.focaleMin, 8);
    expect(Capteur.apsC.focaleMax, 600);
    expect(focaleSuivante(50, Capteur.apsC), 55);
    expect(focalePrecedente(50, Capteur.apsC), 40);
    expect(focaleSuivante(600, Capteur.apsC), isNull);
    expect(focalePrecedente(8, Capteur.apsC), isNull);
    expect(focaleSuivante(47, Capteur.apsC), 50);
    expect(focaleSuivante(5, Capteur.smartphone), 6);
    expect(cranLePlusProche(52, Capteur.apsC), 50);
    expect(cranLePlusProche(1000, Capteur.apsC), 600);
    for (final c in Capteur.values) {
      expect(c.crans, contains(c.focaleDeDepart), reason: c.name);
    }
  });
}
