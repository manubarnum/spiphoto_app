import 'package:flutter_test/flutter_test.dart';
import 'package:spiphoto_app/interface/outils/textes_soleil.dart';
import 'package:spiphoto_app/service/outils/boussole.dart';

void main() {
  group('événements natifs', () {
    test('lecture complète', () {
      final LectureBoussole l = LectureBoussole.depuisEvenement(
          {'disponible': true, 'cap': 212.4, 'precision': 3});
      expect(l.disponible, isTrue);
      expect(l.cap, closeTo(212.4, 1e-9));
      expect(l.precision, 3);
      expect(l.aEtalonner, isFalse);
    });

    test('précision faible : à étalonner', () {
      for (final int p in [0, 1]) {
        expect(
            LectureBoussole.depuisEvenement(
                {'disponible': true, 'cap': 10, 'precision': p}).aEtalonner,
            isTrue);
      }
      expect(
          LectureBoussole.depuisEvenement(
              {'disponible': true, 'cap': 10, 'precision': 2}).aEtalonner,
          isFalse);
    });

    test('sans capteur ou illisible : indisponible', () {
      expect(LectureBoussole.depuisEvenement({'disponible': false}).disponible,
          isFalse);
      expect(LectureBoussole.depuisEvenement(null).disponible, isFalse);
      expect(
          LectureBoussole.depuisEvenement({'disponible': true}).disponible,
          isFalse);
      expect(LectureBoussole.indisponible.aEtalonner, isFalse);
    });

    test('cap ramené entre 0 et 360°, précision bornée', () {
      final LectureBoussole l = LectureBoussole.depuisEvenement(
          {'disponible': true, 'cap': 361, 'precision': 9});
      expect(l.cap, closeTo(1, 1e-9));
      expect(l.precision, 3);
    });
  });

  group('angle relatif', () {
    test('à droite, à gauche, en face', () {
      expect(angleRelatif(126, 90), closeTo(36, 1e-9));
      expect(angleRelatif(234, 270), closeTo(-36, 1e-9));
      expect(angleRelatif(90, 90), 0);
    });

    test('passage par le nord', () {
      expect(angleRelatif(10, 350), closeTo(20, 1e-9));
      expect(angleRelatif(350, 10), closeTo(-20, 1e-9));
      expect(angleRelatif(180, 0), closeTo(180, 1e-9));
    });
  });

  group('consignes', () {
    test('tourner vers la droite ou la gauche', () {
      expect(guideBoussole(36.4, lever: true),
          'Tournez-vous de 36° vers la droite.');
      expect(guideBoussole(-120, lever: false),
          'Tournez-vous de 120° vers la gauche.');
    });

    test('face au soleil à 5° près', () {
      expect(guideBoussole(4.6, lever: true),
          'Vous faites face au lever du soleil.');
      expect(guideBoussole(-3, lever: false),
          'Vous faites face au coucher du soleil.');
    });

    test('cap du téléphone', () {
      expect(libelleCapTelephone(212.4), 'Téléphone orienté à 212° SSO');
    });
  });
}
