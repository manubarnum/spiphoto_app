import 'package:flutter_test/flutter_test.dart';
import 'package:spiphoto_app/interface/outils/textes_prise_de_vue.dart';
import 'package:spiphoto_app/service/galerie_service.dart';
import 'package:spiphoto_app/service/outils/detourage.dart';
import 'package:spiphoto_app/service/outils/exposition.dart';
import 'package:spiphoto_app/service/outils/prise_de_vue.dart';
import 'package:spiphoto_app/service/outils/simulation.dart';

void main() {
  test('ouverture réelle', () {
    expect(ouvertureReelle(1.8), 'f/1,8');
    expect(ouvertureReelle(2.0), 'f/2');
    expect(ouvertureReelle(1.75), 'f/1,8');
  });

  test('durée réelle', () {
    expect(dureeReelle(1 / 125), '1/125\u00A0s');
    expect(dureeReelle(0.0001), '1/10\u202F000\u00A0s');
    expect(dureeReelle(0.5), '0,5\u00A0s');
    expect(dureeReelle(2), '2\u00A0s');
  });

  test('ISO réel', () {
    expect(isoReel(100), 'ISO\u00A0100');
    expect(isoReel(1250), 'ISO\u00A01\u202F250');
  });

  test('réglages sur une ligne', () {
    expect(
      libelleReglagesPhoto(
          const ReglagesPhoto(ouverture: 1.8, duree: 1 / 60, iso: 640)),
      'f/1,8 · 1/60\u00A0s · ISO\u00A0640',
    );
  });

  test('message seulement quand le viseur ne peut pas s\'afficher', () {
    for (final e in EtatPriseDeVue.values) {
      final bool attendu = e == EtatPriseDeVue.refusee ||
          e == EtatPriseDeVue.aucuneCamera ||
          e == EtatPriseDeVue.erreur;
      expect(messageEtatPriseDeVue(e) != null, attendu, reason: e.name);
    }
  });

  test('codes d\'erreur du paquet camera', () {
    expect(PriseDeVueCamera.etatPourErreur('CameraAccessDenied'),
        EtatPriseDeVue.refusee);
    expect(PriseDeVueCamera.etatPourErreur('CameraAccessDeniedWithoutPrompt'),
        EtatPriseDeVue.refusee);
    expect(PriseDeVueCamera.etatPourErreur('cameraNotFound'),
        EtatPriseDeVue.erreur);
  });

  group('simulation', () {
    const photo = ReglagesPhoto(ouverture: 1.8, duree: 1 / 125, iso: 100);
    // f/22 : aucun flou d'arrière-plan, donc aucune remarque de détourage.
    final depart =
        photo.versExposition().avec(Reglage.ouverture, ouvertures.length - 1);
    // ISO au milieu de sa table : pas de remarque de butée.
    final horsButee = depart.avec(Reglage.iso, 12);

    test('écart avec la photo', () {
      expect(libelleEcartPhoto(0), 'Même exposition que la photo');
      expect(libelleEcartPhoto(3), '+1 IL : plus claire que la photo');
      expect(libelleEcartPhoto(-2), '−2/3 IL : plus sombre que la photo');
    });

    test('aucune remarque aux réglages de la photo', () {
      expect(
          remarquesSimulation(parametresSimulation(photo, depart),
              reel: photo, choisie: depart, images: 1),
          isEmpty);
    });

    test('vitesse plus rapide : non simulable', () {
      final p = parametresSimulation(
          photo, depart.avec(Reglage.vitesse, depart.vitesse - 3));
      final r =
          remarquesSimulation(p, reel: photo, choisie: horsButee, images: 1);
      expect(r.single, contains('1/125 s'));
    });

    test('pose longue sans images du viseur', () {
      final p = parametresSimulation(
          photo, depart.avec(Reglage.vitesse, vitesses.length - 1));
      expect(
          remarquesSimulation(p, reel: photo, choisie: horsButee, images: 0)
              .single,
          contains('pas simulée'));
    });

    test('pose longue plafonnée', () {
      final p = parametresSimulation(
          photo, depart.avec(Reglage.vitesse, vitesses.length - 1));
      expect(
          remarquesSimulation(p, reel: photo, choisie: horsButee, images: 16)
              .single,
          'Pose longue simulée sur 0,5 s au plus (16 images du viseur).');
    });

    test('pose longue complète : pas de remarque', () {
      final p = parametresSimulation(
          photo,
          depart.avec(
              Reglage.vitesse, vitesses.indexWhere((v) => v.$1 == '1/8')));
      expect(
          remarquesSimulation(p,
              reel: photo, choisie: horsButee, images: p.images),
          isEmpty);
    });

    test('flou de l\'arrière-plan selon le détourage', () {
      final p = parametresSimulation(photo, photo.versExposition());
      String remarque(EtatDetourage? d) => remarquesSimulation(p,
              reel: photo, choisie: horsButee, images: 1, detourage: d)
          .single;
      expect(remarque(null), 'Détourage du sujet…');
      expect(remarque(EtatDetourage.sujet), contains('plein format'));
      expect(remarque(EtatDetourage.aucunSujet), contains('n\'est pas simulé'));
      expect(remarque(EtatDetourage.indisponible), contains('réseau'));
    });

    test('ISO au maximum : lumière manquante (photo à f/1.5, 1/50, ISO 721)',
        () {
      const interieur = ReglagesPhoto(ouverture: 1.5, duree: 1 / 50, iso: 721);
      final e = departSouhaite(interieur, ouverture: 0, vitesse: 0);
      final p = parametresSimulation(interieur, e);
      expect(sensibilites[e.iso], 25600);
      expect(p.ecartEnTiers, -3);
      expect(
          remarquesSimulation(p, reel: interieur, choisie: e, images: 1),
          contains('ISO au maximum\u00A0: il manque 1\u00A0IL de lumière pour '
              'ces réglages. Ouvrez davantage ou posez plus longtemps.'));
    });

    test('ISO au minimum : lumière en trop', () {
      final reels = photo.versExposition(); // ISO 100, au minimum
      final e = reels.avec(Reglage.vitesse, reels.vitesse + 6);
      final p = parametresSimulation(photo, e);
      expect(
          remarquesSimulation(p, reel: photo, choisie: e, images: 1),
          contains(startsWith(
              'ISO au minimum\u00A0: 2\u00A0IL de lumière en trop')));
    });

    test('enregistrement', () {
      for (final r in ResultatEnregistrement.values) {
        expect(messageEnregistrement(r), isNotEmpty);
      }
    });

    test('légende du partage', () {
      expect(
        legendePartage(const Exposition(ouverture: 15, vitesse: 15, iso: 6)),
        'Simulation SPIPHOTO : f/8 · 1/125 · ISO 400',
      );
    });
  });

  test('nom du fichier enregistré', () {
    expect(GalerieService.nomFichier(DateTime(2026, 12, 3, 9, 5, 7)),
        'SPIPHOTO_simulation_20261203_090507.jpg');
  });

  test('origine des réglages', () {
    expect(texteOrigine(OrigineReglages.calculateur), contains('calculateur'));
    expect(texteOrigine(OrigineReglages.profondeur),
        contains('profondeur de champ'));
  });
}
