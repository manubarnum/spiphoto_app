import 'package:flutter_test/flutter_test.dart';
import 'package:spiphoto_app/interface/outils/textes_capteurs.dart';
import 'package:spiphoto_app/service/outils/capteurs.dart';
import 'package:spiphoto_app/service/outils/profondeur_champ.dart';

const String nbsp = '\u00A0';

void main() {
  test('capteurs', () {
    expect(libelleCapteur(Capteur.unPouce), '1 pouce');
    expect(
        detailCapteur(Capteur.apsC), '23,5${nbsp}×${nbsp}15,6${nbsp}mm · ×1,5');
    expect(detailCapteur(Capteur.pleinFormat),
        '36${nbsp}×${nbsp}24${nbsp}mm · ×1');
  });

  test('focales et angles', () {
    expect(libelleFocaleMm(50), '50${nbsp}mm');
    expect(libelleFocaleMm(6.9), '6,9${nbsp}mm');
    expect(libelleFocaleMm(80.25), '80${nbsp}mm');
    expect(libelleEquivalente(50, Capteur.apsC), '≈${nbsp}75${nbsp}mm éq.');
    expect(libelleEquivalente(50, Capteur.pleinFormat), isNull);
    expect(libelleAngle(46.79), '46,8°');
    expect(libelleAngle(40.0), '40°');
    expect(libelleAngle(114.2), '114°');
  });

  test('phrase d\'équivalence', () {
    expect(phraseEquivalence(50, Capteur.apsC),
        'Un 50${nbsp}mm sur APS-C cadre comme un 75${nbsp}mm en plein format.');
    expect(phraseEquivalence(5, Capteur.smartphone),
        'Un 5${nbsp}mm sur un téléphone cadre comme un 27${nbsp}mm en plein format.');
    expect(phraseEquivalence(50, Capteur.pleinFormat), contains('référence'));
  });

  test('ouvertures', () {
    expect(libelleOuvertureProche(nombreOuvertureExact(12)), 'f/5.6');
    expect(libelleOuvertureProche(2.8), 'f/2.8');
    expect(libelleOuvertureProche(1.8 * 5.4), 'f/10');
    expect(libelleOuvertureProche(22 * 5.4), 'f/114');
    expect(libelleOuvertureProche(32), 'f/32');
    expect(
        phraseOuvertureEquivalente(2.8, Capteur.microQuatreTiers),
        'f/2.8 sur Micro 4/3 floute l\'arrière-plan comme f/5.6 '
        'en plein format, à cadrage égal.');
    expect(phraseOuvertureEquivalente(2.8, Capteur.pleinFormat), isNull);
  });
}
