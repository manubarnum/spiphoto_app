import 'package:flutter_test/flutter_test.dart';
import 'package:spiphoto_app/interface/outils/textes_profondeur.dart';
import 'package:spiphoto_app/service/outils/exposition.dart';
import 'package:spiphoto_app/service/outils/profondeur_champ.dart';

const String nbsp = '\u00A0';

Focale focale(FormatCapteur format, double mm) =>
    format.focales.firstWhere((f) => f.mm == mm);

void main() {
  test('formats', () {
    expect(libelleFormat(FormatCapteur.pleinFormat), 'Plein format');
    expect(libelleFormat(FormatCapteur.apsC), 'APS-C');
    expect(libelleFormat(FormatCapteur.microQuatreTiers), 'Micro 4/3');
    expect(libelleFormat(FormatCapteur.smartphone), 'Smartphone');
  });

  test('focales et équivalents', () {
    expect(libelleFocale(focale(FormatCapteur.apsC, 50)), '50${nbsp}mm');
    expect(
        libelleFocale(focale(FormatCapteur.smartphone, 2.5)), '2,5${nbsp}mm');
    expect(
        libelleEquivalent(focale(FormatCapteur.apsC, 50), FormatCapteur.apsC),
        '≈${nbsp}75${nbsp}mm éq.');
    expect(
        libelleEquivalent(
            focale(FormatCapteur.smartphone, 6), FormatCapteur.smartphone),
        '≈${nbsp}26${nbsp}mm éq.');
    expect(
        libelleEquivalent(
            focale(FormatCapteur.pleinFormat, 50), FormatCapteur.pleinFormat),
        isNull);
  });

  test('distances', () {
    expect(libelleDistance(0.25), '25${nbsp}cm');
    expect(libelleDistance(0.854), '85${nbsp}cm');
    expect(libelleDistance(3), '3${nbsp}m');
    expect(libelleDistance(0.999), '1${nbsp}m');
    expect(libelleDistance(2.5), '2,5${nbsp}m');
    expect(libelleDistance(2.3378), '2,34${nbsp}m');
    expect(libelleDistance(10.467), '10,5${nbsp}m');
    expect(libelleDistance(123.4), '123${nbsp}m');
    expect(libelleDistance(double.infinity), '∞');
  });

  group('zone nette', () {
    final ff50 = focale(FormatCapteur.pleinFormat, 50);
    final f8 = ouvertures.indexOf(8);

    test('zone finie', () {
      final z = zoneNette(ff50, f8, 3);
      expect(libelleZone(z), 'Net de 2,34${nbsp}m à 4,19${nbsp}m');
      expect(libelleTotal(z), '1,85${nbsp}m');
      expect(
          libelleRepartition(z), '66${nbsp}cm devant · 1,19${nbsp}m derrière');
    });

    test('jusqu\'à l\'infini', () {
      final z = zoneNette(ff50, f8, 20);
      expect(libelleZone(z), startsWith('Net de '));
      expect(libelleZone(z), endsWith(' à l\'infini'));
      expect(libelleTotal(z), 'infinie');
      expect(libelleRepartition(z), endsWith(' devant'));
      expect(libelleRepartition(z), isNot(contains('derrière')));
    });
  });
}
