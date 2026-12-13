import 'package:flutter_test/flutter_test.dart';
import 'package:spiphoto_app/interface/outils/textes_prise_de_vue.dart';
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
}
