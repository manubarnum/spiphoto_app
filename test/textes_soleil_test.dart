import 'package:flutter_test/flutter_test.dart';
import 'package:spiphoto_app/interface/outils/textes_soleil.dart';
import 'package:spiphoto_app/service/outils/lieux.dart';
import 'package:spiphoto_app/service/outils/lieux_service.dart';
import 'package:spiphoto_app/service/outils/soleil.dart';

const String nbsp = '\u00A0';

void main() {
  group('heures et durées', () {
    test('heure arrondie à la minute', () {
      expect(
          libelleHeure(DateTime(2026, 12, 21, 7, 5, 10)), '7${nbsp}h${nbsp}05');
      expect(
          libelleHeure(DateTime(2026, 12, 21, 7, 5, 40)), '7${nbsp}h${nbsp}06');
      expect(libelleHeure(DateTime(2026, 6, 21, 21, 59, 50)),
          '22${nbsp}h${nbsp}00');
    });

    test('créneau', () {
      expect(
          libelleCreneau(
              Creneau(DateTime(2026, 1, 1, 8, 9), DateTime(2026, 1, 1, 8, 23))),
          '8${nbsp}h${nbsp}09 – 8${nbsp}h${nbsp}23');
    });

    test('durée', () {
      expect(libelleDuree(const Duration(seconds: 20)), 'moins d\'1${nbsp}min');
      expect(libelleDuree(const Duration(minutes: 38, seconds: 10)),
          '38${nbsp}min');
      expect(libelleDuree(const Duration(minutes: 72)), '1${nbsp}h${nbsp}12');
      expect(libelleDuree(const Duration(hours: 2)), '2${nbsp}h');
      expect(
          libelleDuree(const Duration(minutes: 59, seconds: 40)), '1${nbsp}h');
    });
  });

  group('directions', () {
    test('points cardinaux', () {
      expect(pointCardinal(0), 'N');
      expect(pointCardinal(359), 'N');
      expect(pointCardinal(50.9), 'NE');
      expect(pointCardinal(126.7), 'SE');
      expect(pointCardinal(180), 'S');
      expect(pointCardinal(233.3), 'SO');
      expect(pointCardinal(247.5), 'OSO');
      expect(pointCardinal(270), 'O');
      expect(pointCardinal(309.1), 'NO');
    });

    test('cap', () {
      expect(libelleCap(126.7), '127°${nbsp}SE');
      expect(libelleCap(359.7), '0°${nbsp}N');
    });
  });

  group('dates', () {
    final DateTime maintenant = DateTime(2026, 12, 13, 15, 0);

    test('aujourd\'hui, demain, hier', () {
      expect(libelleDate(DateTime(2026, 12, 13), maintenant),
          'Aujourd\'hui, dimanche 13 décembre');
      expect(libelleDate(DateTime(2026, 12, 14), maintenant),
          'Demain, lundi 14 décembre');
      expect(libelleDate(DateTime(2026, 12, 12), maintenant),
          'Hier, samedi 12 décembre');
    });

    test('autre jour, 1er, autre année', () {
      expect(
          libelleDate(DateTime(2026, 12, 21), maintenant), 'Lundi 21 décembre');
      expect(libelleDate(DateTime(2027, 1, 1), maintenant),
          'Vendredi 1er janvier 2027');
    });
  });

  group('lieux', () {
    test('commune', () {
      const Lieu forges = LieuxService.lieuParDefaut;
      expect(libelleLieu(forges), 'Forges-les-Eaux');
      expect(detailLieu(forges), '76440 · Seine-Maritime');
    });

    test('position du téléphone', () {
      final Lieu p = Lieu.position(49.613, -1.548);
      expect(libelleLieu(p), 'Position du téléphone');
      expect(detailLieu(p), '49,61°${nbsp}N · 1,55°${nbsp}O');
    });

    test('commune sans détail', () {
      expect(detailLieu(const Lieu(nom: 'X', latitude: 0, longitude: 0)), '');
    });
  });

  group('fuseau', () {
    const Lieu forges = LieuxService.lieuParDefaut;
    const Lieu saintDenis = Lieu(
        nom: 'Saint-Denis',
        codePostal: '97400',
        latitude: -20.9,
        longitude: 55.45);
    final DateTime hiver = DateTime(2026, 12, 21);
    final DateTime ete = DateTime(2026, 6, 21);

    test('métropole à l\'heure de Paris : pas d\'avertissement', () {
      expect(fuseauDouteux(forges, hiver, const Duration(hours: 1)), isFalse);
      expect(fuseauDouteux(forges, ete, const Duration(hours: 2)), isFalse);
    });

    test('téléphone réglé ailleurs : avertissement', () {
      expect(fuseauDouteux(forges, hiver, const Duration(hours: -5)), isTrue);
    });

    test('outre-mer', () {
      expect(
          fuseauDouteux(saintDenis, hiver, const Duration(hours: 1)), isTrue);
      expect(fuseauDouteux(saintDenis, ete, const Duration(hours: 4)), isFalse);
    });

    test('position du téléphone : jamais d\'avertissement', () {
      expect(
          fuseauDouteux(
              Lieu.position(-20.9, 55.45), hiver, const Duration(hours: 1)),
          isFalse);
    });
  });

  group('régions polaires', () {
    test('nuit polaire et soleil de minuit', () {
      expect(
          soleilSansLeverNiCoucher(
              creneaux(DateTime(2026, 12, 21), 69.65, 18.96)),
          'Le soleil ne se lève pas ce jour-là.');
      expect(
          soleilSansLeverNiCoucher(
              creneaux(DateTime(2026, 6, 21), 69.65, 18.96)),
          'Le soleil ne se couche pas ce jour-là.');
    });
  });

  group('messages', () {
    test('un message par échec, aucun en cas de succès', () {
      for (final EtatPosition e in EtatPosition.values) {
        expect(messagePosition(e) == null, e == EtatPosition.obtenue);
      }
      for (final EtatRecherche e in EtatRecherche.values) {
        expect(messageRecherche(e) == null, e == EtatRecherche.trouve);
      }
      expect(messageRecherche(EtatRecherche.horsLigne),
          contains('lieux enregistrés'));
    });
  });
}
