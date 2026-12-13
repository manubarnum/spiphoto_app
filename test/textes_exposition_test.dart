import 'package:flutter_test/flutter_test.dart';
import 'package:spiphoto_app/interface/outils/textes_exposition.dart';
import 'package:spiphoto_app/service/outils/exposition.dart';

const String nbsp = '\u00A0';

Exposition expo(double f, String vitesse, int iso) => Exposition(
      ouverture: ouvertures.indexOf(f),
      vitesse: vitesses.indexWhere((v) => v.$1 == vitesse),
      iso: sensibilites.indexOf(iso),
    );

void main() {
  test('libellés des réglages', () {
    expect(libelleOuverture(ouvertures.indexOf(8)), 'f/8');
    expect(libelleOuverture(ouvertures.indexOf(5.6)), 'f/5.6');
    expect(libelleVitesse(vitesses.length - 1), '30″');
    expect(libelleIso(sensibilites.indexOf(6400)), 'ISO${nbsp}6400');
    expect(libelleIso(sensibilites.indexOf(25600)), 'ISO${nbsp}25\u202F600');
  });

  test('quantités et écarts en IL', () {
    expect(ecartIL(0), '0${nbsp}IL');
    expect(ecartIL(3), '+1${nbsp}IL');
    expect(ecartIL(-2), '−2/3${nbsp}IL');
    expect(ecartIL(4), '+1${nbsp}IL${nbsp}1/3');
    expect(quantiteIL(-6), '2${nbsp}IL');
  });

  test('libellé de la jauge', () {
    expect(libelleEcart(0), 'Exposition correcte');
    expect(libelleEcart(-2), 'Sous-exposée de 2/3${nbsp}IL');
    expect(libelleEcart(4), 'Surexposée de 1${nbsp}IL${nbsp}1/3');
  });

  group('explicationEquivalence', () {
    test('f/8 → f/11 compensé par la vitesse', () {
      expect(
        explicationEquivalence(
            expo(8, '1/250', 100), expo(11, '1/125', 100), Reglage.ouverture),
        'f/8 → f/11$nbsp: −1${nbsp}IL · donc '
        '1/250 → 1/125$nbsp: +1${nbsp}IL',
      );
    });

    test('ISO monté, vitesse compensée', () {
      expect(
        explicationEquivalence(
            expo(8, '1/250', 100), expo(8, '1/320', 125), Reglage.iso),
        'ISO${nbsp}100 → ISO${nbsp}125$nbsp: +1/3${nbsp}IL · donc '
        '1/250 → 1/320$nbsp: −1/3${nbsp}IL',
      );
    });

    test('réglage revenu à sa valeur : null', () {
      final e = expo(8, '1/250', 100);
      expect(explicationEquivalence(e, e, Reglage.ouverture), isNull);
    });
  });

  test('légendes de la vignette', () {
    int o(double f) => ouvertures.indexOf(f);
    int v(String l) => vitesses.indexWhere((x) => x.$1 == l);
    int s(int iso) => sensibilites.indexOf(iso);
    expect(legendeProfondeur(o(2.8)), 'faible');
    expect(legendeProfondeur(o(8)), 'moyenne');
    expect(legendeProfondeur(o(11)), 'grande');
    expect(legendeMouvement(v('1/500')), 'figé');
    expect(legendeMouvement(v('1/125')), 'léger flou');
    expect(legendeMouvement(v('1/15')), 'filé');
    expect(legendeGrain(s(400)), 'faible');
    expect(legendeGrain(s(3200)), 'visible');
    expect(legendeGrain(s(6400)), 'fort');
  });

  test('libellés du mode du boîtier', () {
    expect(libelleModeBoitier(ModeBoitier.prioriteOuverture),
        '≈${nbsp}mode A / Av (priorité ouverture)');
    expect(libelleModeBoitier(ModeBoitier.prioriteVitesse),
        '≈${nbsp}mode S / Tv (priorité vitesse)');
    expect(libelleModeBoitier(ModeBoitier.manuelIsoAuto),
        '≈${nbsp}mode M + ISO auto');
    expect(libelleModeBoitier(ModeBoitier.manuel), '≈${nbsp}mode M (Manuel)');
    expect(libelleModeBoitier(null), startsWith('≈${nbsp}mode A, S ou M'));
    expect(aideModeBoitier(libre: false), contains('mesure de lumière'));
    expect(aideModeBoitier(libre: true), contains('indicateur d\'exposition'));
  });
}
