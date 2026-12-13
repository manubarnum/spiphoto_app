import 'package:flutter_test/flutter_test.dart';
import 'package:spiphoto_app/service/outils/exposition.dart';

int o(double f) => ouvertures.indexOf(f);
int v(String libelle) => vitesses.indexWhere((x) => x.$1 == libelle);
int s(int iso) => sensibilites.indexOf(iso);

Exposition expo(double f, String vitesse, int iso) =>
    Exposition(ouverture: o(f), vitesse: v(vitesse), iso: s(iso));

void main() {
  group('tables', () {
    test('commencent et finissent sur un IL entier', () {
      for (final r in Reglage.values) {
        expect((r.nombreDeCrans - 1) % 3, 0, reason: '$r');
      }
      expect([for (var i = 0; i < ouvertures.length; i += 3) ouvertures[i]],
          [1.4, 2, 2.8, 4, 5.6, 8, 11, 16, 22]);
      expect([
        for (var i = 0; i < vitesses.length; i += 3) vitesses[i].$1
      ], [
        '1/4000',
        '1/2000',
        '1/1000',
        '1/500',
        '1/250',
        '1/125',
        '1/60',
        '1/30',
        '1/15',
        '1/8',
        '1/4',
        '0,5″',
        '1″',
        '2″',
        '4″',
        '8″',
        '15″',
        '30″',
      ]);
      expect([for (var i = 0; i < sensibilites.length; i += 3) sensibilites[i]],
          [100, 200, 400, 800, 1600, 3200, 6400, 12800, 25600]);
    });

    test('valeurs croissantes, sans doublon', () {
      for (var i = 1; i < ouvertures.length; i++) {
        expect(ouvertures[i], greaterThan(ouvertures[i - 1]));
      }
      for (var i = 1; i < vitesses.length; i++) {
        expect(vitesses[i].$2, greaterThan(vitesses[i - 1].$2));
      }
      for (var i = 1; i < sensibilites.length; i++) {
        expect(sensibilites[i], greaterThan(sensibilites[i - 1]));
      }
    });

    test('réglage de départ : f/8, 1/125, ISO 100', () {
      expect(Exposition.depart, expo(8, '1/125', 100));
      expect(Exposition.depart.estValide, isTrue);
    });
  });

  group('compenser (mode Équivalence)', () {
    final depart = expo(8, '1/250', 100);

    test('f/8 → f/11, ISO verrouillé : 1/250 → 1/125', () {
      expect(compenser(depart, Reglage.ouverture, o(11), Reglage.iso),
          expo(11, '1/125', 100));
    });

    test('f/8 → f/11, vitesse verrouillée : ISO 100 → 200', () {
      expect(compenser(depart, Reglage.ouverture, o(11), Reglage.vitesse),
          expo(11, '1/250', 200));
    });

    test('pas en tiers : f/8 → f/9 donne 1/250 → 1/200', () {
      expect(compenser(depart, Reglage.ouverture, o(9), Reglage.iso),
          expo(9, '1/200', 100));
    });

    test('vitesse plus lente compensée par l\'ISO, ouverture verrouillée', () {
      expect(
          compenser(expo(8, '1/250', 400), Reglage.vitesse, v('1/60'),
              Reglage.ouverture),
          expo(8, '1/60', 100));
    });

    test('ISO plus haut compensé par la vitesse', () {
      expect(compenser(depart, Reglage.iso, s(400), Reglage.ouverture),
          expo(8, '1/1000', 400));
    });

    test('l\'exposition est conservée', () {
      final e = compenser(depart, Reglage.ouverture, o(4), Reglage.iso)!;
      expect(e.ecartEnTiers(depart), 0);
    });

    test('butée : compensation impossible → null', () {
      // Ouvrir de 1 IL demanderait ISO 50.
      expect(compenser(depart, Reglage.ouverture, o(5.6), Reglage.vitesse),
          isNull);
      // Fermer à f/22 demanderait 1/250 × 2^3 = 1/30 : possible…
      expect(compenser(depart, Reglage.ouverture, o(22), Reglage.iso),
          expo(22, '1/30', 100));
      // … mais 1/4000 → 1/8000 n'existe pas.
      expect(
          compenser(
              expo(8, '1/4000', 100), Reglage.ouverture, o(5.6), Reglage.iso),
          isNull);
    });

    test('index hors table → null', () {
      expect(compenser(depart, Reglage.ouverture, -1, Reglage.iso), isNull);
      expect(
          compenser(depart, Reglage.ouverture, ouvertures.length, Reglage.iso),
          isNull);
    });

    test('réglage modifié verrouillé : erreur', () {
      expect(() => compenser(depart, Reglage.iso, s(200), Reglage.iso),
          throwsArgumentError);
    });
  });

  group('ecartEnTiers (mode Libre)', () {
    final reference = expo(8, '1/125', 100);

    test('nul pour la même exposition par un autre réglage', () {
      expect(expo(5.6, '1/250', 100).ecartEnTiers(reference), 0);
      expect(reference.ecartEnTiers(reference), 0);
    });

    test('positif : surexposée', () {
      expect(expo(5.6, '1/125', 100).ecartEnTiers(reference), 3);
      expect(expo(8, '1/100', 125).ecartEnTiers(reference), 2);
    });

    test('négatif : sous-exposée', () {
      expect(expo(9, '1/125', 100).ecartEnTiers(reference), -1);
      expect(expo(11, '1/250', 100).ecartEnTiers(reference), -6);
    });
  });

  group('arrondiAuILEntier', () {
    test('IL entiers inchangés', () {
      final e = expo(8, '1/125', 100);
      expect(e.arrondiAuILEntier(), e);
    });

    test('un seul réglage en tiers : IL entier le plus proche', () {
      expect(expo(9, '1/125', 100).arrondiAuILEntier(), expo(8, '1/125', 100));
      expect(
          expo(10, '1/125', 100).arrondiAuILEntier(), expo(11, '1/125', 100));
    });

    test('deux réglages compensés au tiers : exposition conservée', () {
      final e = expo(9, '1/200', 100);
      final a = e.arrondiAuILEntier();
      expect(a, expo(8, '1/250', 100));
      expect(a.ecartEnTiers(e), 0);
    });

    test('trois réglages en tiers : exposition conservée', () {
      // f/9, 1/160, ISO 160 : même exposition que f/8, 1/250, ISO 200.
      // Arrondir chacun au plus proche (f/8, 1/125, ISO 200) donnerait
      // +1 IL.
      final e = expo(9, '1/160', 160);
      expect(e.ecartEnTiers(expo(8, '1/250', 200)), 0);
      final a = e.arrondiAuILEntier();
      expect(a.ecartEnTiers(e), 0);
      expect(a.estValide, isTrue);
      for (final r in Reglage.values) {
        expect(a.index(r) % 3, 0);
      }
    });

    test('bords de table', () {
      final e = Exposition(
          ouverture: ouvertures.length - 2,
          vitesse: vitesses.length - 2,
          iso: 1);
      final a = e.arrondiAuILEntier();
      expect(a.estValide, isTrue);
    });
  });

  group('intensités des effets', () {
    test('flou : 1 à f/1.4, 0 à f/22, décroissant', () {
      expect(intensiteFlou(o(1.4)), 1);
      expect(intensiteFlou(o(22)), 0);
      expect(intensiteFlou(o(4)), greaterThan(intensiteFlou(o(8))));
    });

    test('traînée : 0 jusqu\'à 1/500, 1 à partir de 0,5 s', () {
      expect(intensiteFile(v('1/4000')), 0);
      expect(intensiteFile(v('1/500')), 0);
      expect(intensiteFile(v('1/125')), inExclusiveRange(0, 1));
      expect(intensiteFile(v('0,5″')), 1);
      expect(intensiteFile(v('30″')), 1);
    });

    test('grain : 0 à ISO 100, 1 à ISO 25 600', () {
      expect(intensiteGrain(s(100)), 0);
      expect(intensiteGrain(s(25600)), 1);
      expect(intensiteGrain(s(1600)), 0.5);
    });
  });

  group('modeBoitier', () {
    ModeBoitier? mode(Reglage verrouille, Reglage? modifie,
            {bool libre = false}) =>
        modeBoitier(libre: libre, verrouille: verrouille, modifie: modifie);

    test('ISO verrouillé + ouverture modifiée : priorité ouverture', () {
      expect(
          mode(Reglage.iso, Reglage.ouverture), ModeBoitier.prioriteOuverture);
    });

    test('ISO verrouillé + vitesse modifiée : priorité vitesse', () {
      expect(mode(Reglage.iso, Reglage.vitesse), ModeBoitier.prioriteVitesse);
    });

    test('ouverture ou vitesse verrouillée, l\'autre modifiée : M + ISO auto',
        () {
      expect(
          mode(Reglage.ouverture, Reglage.vitesse), ModeBoitier.manuelIsoAuto);
      expect(
          mode(Reglage.vitesse, Reglage.ouverture), ModeBoitier.manuelIsoAuto);
    });

    test('ISO modifié : le boîtier choisit le réglage non verrouillé', () {
      expect(
          mode(Reglage.ouverture, Reglage.iso), ModeBoitier.prioriteOuverture);
      expect(mode(Reglage.vitesse, Reglage.iso), ModeBoitier.prioriteVitesse);
    });

    test('mode Libre : M', () {
      expect(mode(Reglage.iso, null, libre: true), ModeBoitier.manuel);
      expect(mode(Reglage.iso, Reglage.ouverture, libre: true),
          ModeBoitier.manuel);
    });

    test('aucun réglage modifié : null', () {
      expect(mode(Reglage.iso, null), isNull);
      expect(mode(Reglage.iso, Reglage.iso), isNull);
    });
  });
}
