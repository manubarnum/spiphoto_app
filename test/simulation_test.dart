import 'package:flutter_test/flutter_test.dart';
import 'package:spiphoto_app/service/outils/exposition.dart';
import 'package:spiphoto_app/service/outils/simulation.dart';

int iVitesse(String libelle) => vitesses.indexWhere((v) => v.$1 == libelle);
int iOuverture(double n) => ouvertures.indexOf(n);
int iIso(int iso) => sensibilites.indexOf(iso);

Exposition reglage(double n, String vitesse, int iso) => Exposition(
    ouverture: iOuverture(n), vitesse: iVitesse(vitesse), iso: iIso(iso));

void main() {
  // Photo typique d'un téléphone en plein jour.
  const photo = ReglagesPhoto(ouverture: 1.8, duree: 1 / 125, iso: 100);

  group('valeurs exactes des tables', () {
    test('durées', () {
      expect(dureeExacte(0), closeTo(1 / 4000, 1e-9));
      expect(dureeExacte(iVitesse('1/125')), closeTo(1 / 125, 1e-9));
      expect(dureeExacte(iVitesse('1/60')), closeTo(1 / 62.5, 1e-9));
      expect(dureeExacte(vitesses.length - 1), closeTo(32.768, 1e-6));
    });

    test('sensibilités', () {
      expect(isoExact(0), 100);
      expect(isoExact(sensibilites.length - 1), closeTo(25600, 1e-6));
    });
  });

  group('ReglagesPhoto', () {
    test('valeurs EXIF manquantes ou absurdes', () {
      expect(ReglagesPhoto.depuisValeurs(ouverture: 1.8, duree: 0.01), isNull);
      expect(ReglagesPhoto.depuisValeurs(ouverture: 1.8, duree: 0, iso: 100),
          isNull);
      expect(ReglagesPhoto.depuisValeurs(ouverture: -1, duree: 0.01, iso: 100),
          isNull);
      final r =
          ReglagesPhoto.depuisValeurs(ouverture: 1.8, duree: 0.01, iso: 125);
      expect(r?.iso, 125.0);
    });

    test('placée sur les valeurs nominales les plus proches', () {
      expect(photo.versExposition(), reglage(1.8, '1/125', 100));
      expect(
        const ReglagesPhoto(ouverture: 1.7, duree: 1 / 60, iso: 640)
            .versExposition(),
        reglage(1.8, '1/60', 640),
      );
    });

    test('hors des tables : bornée', () {
      const r = ReglagesPhoto(ouverture: 1.2, duree: 1 / 8000, iso: 50);
      expect(r.versExposition(), reglage(1.4, '1/4000', 100));
    });

    test('écart nul au départ, à l\'arrondi près', () {
      expect(photo.ecartEnTiers(photo.versExposition()), 0);
      const r = ReglagesPhoto(ouverture: 1.7, duree: 1 / 60, iso: 640);
      expect(r.ecartEnTiers(r.versExposition()), 0);
    });

    test('écart en tiers d\'IL selon chaque réglage', () {
      final depart = photo.versExposition();
      expect(
          photo.ecartEnTiers(depart.avec(Reglage.vitesse, depart.vitesse + 3)),
          3);
      expect(
          photo.ecartEnTiers(
              depart.avec(Reglage.ouverture, depart.ouverture + 6)),
          -6);
      expect(photo.ecartEnTiers(depart.avec(Reglage.iso, depart.iso + 1)), 1);
    });

    test('hors des tables : l\'écart garde la valeur réelle', () {
      // 1/8000 et ISO 50 : le départ (1/4000, ISO 100) est 2 IL plus clair.
      const r = ReglagesPhoto(ouverture: 1.8, duree: 1 / 8000, iso: 50);
      expect(r.ecartEnTiers(r.versExposition()), 6);
      // f/1.2 : f/1.4 est un peu plus sombre (−1,4 tiers, arrondi à −1).
      const lumineux = ReglagesPhoto(ouverture: 1.2, duree: 1 / 125, iso: 100);
      expect(lumineux.ecartEnTiers(lumineux.versExposition()), -1);
    });
  });

  group('parametresSimulation', () {
    test('mêmes réglages : ni écart, ni rafale, ni grain', () {
      final p = parametresSimulation(photo, photo.versExposition());
      expect(p.ecartEnTiers, 0);
      expect(p.images, 1);
      expect(p.grain, 0);
      expect(p.vitesseNonSimulable, isFalse);
      // Le flou suit l'ouverture choisie, comme sur un plein format : le
      // petit capteur du téléphone n'en donne presque pas à f/1.8.
      expect(p.rayonFlou, greaterThan(0.7 * rayonFlouMax));
    });

    test('neutre seulement sans aucun effet', () {
      final p = parametresSimulation(photo, reglage(22, '1/125', 100));
      // f/22 au lieu de f/1.8 : plus sombre, mais aucun flou.
      expect(p.ecartEnTiers, isNegative);
      expect(p.neutre, isFalse);
    });

    test('gain = 2^écart', () {
      final p = parametresSimulation(photo, reglage(1.8, '1/60', 100));
      expect(p.ecartEnTiers, 3);
      expect(p.gain, closeTo(2, 1e-9));
    });

    test('pose longue : images de la rafale', () {
      expect(parametresSimulation(photo, reglage(1.8, '1/30', 100)).images, 1);
      expect(parametresSimulation(photo, reglage(1.8, '1/8', 100)).images, 4);
      final demi = parametresSimulation(photo, reglage(1.8, '0,5″', 100));
      expect(demi.images, 15);
      expect(demi.rafalePlafonnee, isFalse);
      expect(demi.dureeSimulee, closeTo(0.5, 1e-9));
    });

    test('pose très longue : rafale plafonnée', () {
      final p = parametresSimulation(photo, reglage(1.8, '2″', 100));
      expect(p.images, maxImagesRafale);
      expect(p.rafalePlafonnee, isTrue);
    });

    test('pose plus courte que la photo : non simulable', () {
      const lente = ReglagesPhoto(ouverture: 1.8, duree: 1 / 60, iso: 800);
      expect(
          parametresSimulation(lente, reglage(1.8, '1/500', 800))
              .vitesseNonSimulable,
          isTrue);
      // Même vitesse aux arrondis près (1/60 nominal = 1/62,5 exact).
      expect(
          parametresSimulation(lente, reglage(1.8, '1/60', 800))
              .vitesseNonSimulable,
          isFalse);
      expect(
          parametresSimulation(lente, reglage(1.8, '1/30', 800))
              .vitesseNonSimulable,
          isFalse);
    });

    test('flou de l\'arrière-plan selon l\'ouverture', () {
      expect(parametresSimulation(photo, reglage(1.4, '1/125', 100)).rayonFlou,
          closeTo(rayonFlouMax, 1e-9));
      expect(intensiteFlouOptique(iOuverture(2.8)), closeTo(0.47, 0.01));
      expect(intensiteFlouOptique(iOuverture(8)), closeTo(0.12, 0.01));
      expect(intensiteFlouOptique(ouvertures.length - 1), 0);
    });

    test('grain : seulement si l\'ISO monte', () {
      expect(intensiteGrainAjoute(100, sensibilites.length - 1), 1);
      expect(intensiteGrainAjoute(100, iIso(800)), closeTo(3 / 8, 1e-9));
      expect(intensiteGrainAjoute(800, iIso(100)), 0);
      expect(intensiteGrainAjoute(800, iIso(800)), 0);
      expect(parametresSimulation(photo, reglage(1.8, '1/125', 25600)).grain,
          closeTo(grainMax, 1e-9));
    });
  });

  group('departSouhaite', () {
    test('sans souhait : réglages de la photo', () {
      expect(departSouhaite(photo), photo.versExposition());
    });

    test('ouverture et vitesse reprises, ISO compensé', () {
      // f/8 et 1/30 : −4 IL 1/3 par l'ouverture, +2 IL par la vitesse.
      final e = departSouhaite(photo,
          ouverture: iOuverture(8), vitesse: iVitesse('1/30'));
      expect(e.ouverture, iOuverture(8));
      expect(e.vitesse, iVitesse('1/30'));
      expect(photo.ecartEnTiers(e), 0);
      expect(sensibilites[e.iso], 500);
    });

    test('écart du mode Libre conservé', () {
      final e =
          departSouhaite(photo, ouverture: iOuverture(4), ecartEnTiers: 3);
      expect(photo.ecartEnTiers(e), 3);
    });

    test('ISO en butée : écart non nul', () {
      // f/22 au 1/4000 : il faudrait bien plus que ISO 25 600.
      final e =
          departSouhaite(photo, ouverture: ouvertures.length - 1, vitesse: 0);
      expect(e.iso, sensibilites.length - 1);
      expect(photo.ecartEnTiers(e), isNegative);
    });
  });
}
