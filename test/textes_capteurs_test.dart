import 'package:flutter_test/flutter_test.dart';
import 'package:spiphoto_app/interface/outils/textes_capteurs.dart';
import 'package:spiphoto_app/service/outils/capteurs.dart';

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
    expect(libelleOuvertureCalculee(2.8), 'f/2.8');
    expect(libelleOuvertureCalculee(2.8 * 1.5), 'f/4.2');
    expect(libelleOuvertureCalculee(4.0), 'f/4');
    expect(libelleOuvertureCalculee(1.8 * 5.4), 'f/9.7');
    expect(libelleOuvertureCalculee(22 * 5.4), 'f/119');
    expect(
        phraseOuvertureEquivalente(2.8, Capteur.microQuatreTiers),
        'f/2.8 sur Micro 4/3 floute l\'arrière-plan comme f/5.6 '
        'en plein format, à cadrage égal.');
    expect(phraseOuvertureEquivalente(2.8, Capteur.pleinFormat), isNull);
  });

  test('lien et légende', () {
    expect(libelleLienProfondeur(Capteur.apsC), 'Voir la profondeur de champ');
    expect(libelleLienProfondeur(Capteur.unPouce), contains('Micro 4/3'));
    expect(legendeCadrage(depasse: false), isNot(contains('dépasse')));
    expect(legendeCadrage(depasse: true), endsWith('dépasse la photo.'));
  });

  test('légende du schéma de l\'angle', () {
    expect(legendeAngle(50, Capteur.apsC), '50\u00A0mm · 26,4° en largeur');
    expect(
        legendeAngle(50, Capteur.pleinFormat), '50\u00A0mm · 39,6° en largeur');
  });
}
