import 'package:flutter_test/flutter_test.dart';
import 'package:spiphoto_app/interface/outils/textes_capteurs.dart';
import 'package:spiphoto_app/service/outils/objectifs.dart';

// Valeurs relevées sur un téléphone Xiaomi (caractéristiques Camera2) :
// principale, avant, ultra grand-angle, et deux caméras logiques qui
// regroupent la principale et l'ultra grand-angle avec un capteur annoncé
// faux pour le calcul.
Map<String, Object> camera(
        String id, String sens, double focale, double largeur, double hauteur,
        {bool logique = false}) =>
    {
      'id': id,
      'sens': sens,
      'focales': [focale],
      'largeur': largeur,
      'hauteur': hauteur,
      'logique': logique,
    };

final List<Object?> xiaomi = [
  camera('0', 'arriere', 4.941, 6.5536, 4.9152),
  camera('1', 'avant', 2.24, 3.64, 2.73),
  camera('2', 'arriere', 1.65, 3.65568, 2.74176),
  camera('3', 'arriere', 4.941, 8.19, 6.14, logique: true),
  camera('4', 'arriere', 4.941, 8.19, 6.14, logique: true),
];

void main() {
  test('objectifs du Xiaomi : logiques écartées, ordre arrière puis avant', () {
    final List<ObjectifTelephone> o = objectifsDepuisCanal(xiaomi);
    expect(o.map((e) => e.id), ['2', '0', '1']);
    expect(o[0].focaleEquivalente, closeTo(15.6, 0.1));
    expect(o[1].focaleEquivalente, closeTo(26.1, 0.1));
    expect(o[1].coefficient, closeTo(5.28, 0.01));
    expect(o[2].sens, SensObjectif.avant);
  });

  test('caméra logique gardée si ses caméras physiques sont cachées', () {
    final List<ObjectifTelephone> o = objectifsDepuisCanal([
      camera('3', 'arriere', 4.941, 6.5536, 4.9152, logique: true),
      camera('1', 'avant', 2.24, 3.64, 2.73),
    ]);
    expect(o.map((e) => e.id), ['3', '1']);
    expect(o.first.principal, isTrue);
  });

  test('doublons et entrées invalides retirés', () {
    final List<ObjectifTelephone> o = objectifsDepuisCanal([
      camera('0', 'arriere', 4.941, 6.5536, 4.9152),
      camera('5', 'arriere', 4.94, 6.55, 4.92),
      {'id': '6', 'sens': 'arriere', 'focales': <double>[]},
      {
        'id': '7',
        'sens': 'arriere',
        'focales': [0.0],
        'largeur': 1.0,
        'hauteur': 1.0
      },
      'pas une carte',
    ]);
    expect(o.map((e) => e.id), ['0']);
    expect(objectifsDepuisCanal(const []), isEmpty);
  });

  test('textes', () {
    final List<ObjectifTelephone> o = objectifsDepuisCanal(xiaomi);
    expect(o.map(natureObjectif),
        ['Ultra grand-angle', 'Principal', 'Caméra avant']);
    expect(o.where((e) => e.principal).map((e) => e.id), ['0']);
    expect(detailObjectif(o[1]),
        '4,94\u00A0mm réels · capteur 6,6\u00A0×\u00A04,9\u00A0mm · ×5,3');
    expect(equivalentObjectif(o[1]), '≈\u00A026\u00A0mm éq.');
  });
}
