import 'package:spiphoto_app/service/outils/prise_de_vue.dart';
import 'package:spiphoto_app/service/outils/simulation.dart';

/// Textes de l'outil Prise de vue (fonctions pures, testées).

/// Nombre décimal à la française, sans zéro inutile : 1,8 ; 2 ; 0,5.
String _decimal(double v, {int chiffres = 1}) {
  final String s = v.toStringAsFixed(chiffres);
  final String court = s.contains('.')
      ? s.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '')
      : s;
  return court.replaceAll('.', ',');
}

String _milliers(int n) {
  final String s = n.toString();
  final StringBuffer b = StringBuffer();
  for (int i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write('\u202F');
    b.write(s[i]);
  }
  return b.toString();
}

/// Ouverture réelle : « f/1,8 ».
String ouvertureReelle(double n) => 'f/${_decimal(n)}';

/// Durée de pose réelle : « 1/125 s » sous 0,3 s, sinon « 0,5 s », « 2 s ».
String dureeReelle(double t) => t < 0.3
    ? '1/${_milliers((1 / t).round())}\u00A0s'
    : '${_decimal(t)}\u00A0s';

/// Sensibilité réelle : « ISO 1 250 ».
String isoReel(double iso) => 'ISO\u00A0${_milliers(iso.round())}';

/// Réglages réels d'une photo sur une ligne.
String libelleReglagesPhoto(ReglagesPhoto r) =>
    '${ouvertureReelle(r.ouverture)} · ${dureeReelle(r.duree)} · '
    '${isoReel(r.iso)}';

/// Message quand le viseur ne peut pas s'afficher ; null sinon.
String? messageEtatPriseDeVue(EtatPriseDeVue etat) => switch (etat) {
      EtatPriseDeVue.refusee =>
        'L\'appli n\'a pas accès à l\'appareil photo. Autorisez-le dans '
            'les réglages du téléphone (Applications › SPIPHOTO › '
            'Autorisations), puis réessayez.',
      EtatPriseDeVue.aucuneCamera =>
        'Ce téléphone n\'a pas d\'appareil photo utilisable.',
      EtatPriseDeVue.erreur =>
        'L\'appareil photo n\'a pas pu démarrer. Fermez les autres '
            'applis qui l\'utilisent, puis réessayez.',
      EtatPriseDeVue.fermee ||
      EtatPriseDeVue.ouverture ||
      EtatPriseDeVue.prete =>
        null,
    };

/// Sous la photo quand ses EXIF ne donnent pas les réglages.
const String reglagesInconnus =
    'Ce téléphone n\'indique pas les réglages de la photo\u00A0: les '
    'simulations ne sont pas possibles.';
