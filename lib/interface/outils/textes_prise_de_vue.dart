import 'package:spiphoto_app/interface/outils/textes_exposition.dart'
    show ecartIL, libelleIso, libelleOuverture, libelleVitesse, quantiteIL;
import 'package:spiphoto_app/service/galerie_service.dart';
import 'package:spiphoto_app/service/outils/detourage.dart';
import 'package:spiphoto_app/service/outils/exposition.dart';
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

/// Écart d'exposition de la simulation avec la photo.
String libelleEcartPhoto(int tiers) => switch (tiers.sign) {
      1 => '${ecartIL(tiers)}\u00A0: plus claire que la photo',
      -1 => '${ecartIL(tiers)}\u00A0: plus sombre que la photo',
      _ => 'Même exposition que la photo',
    };

/// Remarques sur ce que la simulation ne peut pas montrer. [images] est
/// le nombre d'images du viseur réellement moyennées ; [choisie], les
/// réglages simulés (ISO en butée).
List<String> remarquesSimulation(
  ParametresSimulation p, {
  required ReglagesPhoto reel,
  required Exposition choisie,
  required int images,
  EtatDetourage? detourage,
}) {
  return [
    if (p.ecartEnTiers < 0 && choisie.iso == sensibilites.length - 1)
      'ISO au maximum\u00A0: il manque ${quantiteIL(p.ecartEnTiers)} de '
          'lumière pour ces réglages. Ouvrez davantage ou posez plus '
          'longtemps.'
    else if (p.ecartEnTiers > 0 && choisie.iso == 0)
      'ISO au minimum\u00A0: ${quantiteIL(p.ecartEnTiers)} de lumière en '
          'trop pour ces réglages. Fermez davantage ou posez moins '
          'longtemps.',
    if (p.rayonFlou > 0)
      switch (detourage) {
        null => 'Détourage du sujet…',
        EtatDetourage.sujet =>
          'Flou de l\'arrière-plan simulé comme sur un appareil plein '
              'format\u00A0: le petit capteur du téléphone n\'en donne presque '
              'pas.',
        EtatDetourage.aucunSujet =>
          'Aucun sujet au premier plan\u00A0: le flou de l\'arrière-plan '
              'n\'est pas simulé.',
        EtatDetourage.indisponible =>
          'Détourage indisponible pour l\'instant (module Google téléchargé '
              'à la première utilisation, réseau requis)\u00A0: le flou de '
              'l\'arrière-plan n\'est pas simulé.',
      },
    if (p.vitesseNonSimulable)
      'Plus rapide que la photo (${dureeReelle(reel.duree)})\u00A0: un '
          'mouvement déjà flou ne peut pas être figé après coup. Il faut '
          'régler la vitesse à la prise de vue.',
    if (p.images > 1 && images < 2)
      'Ce téléphone ne fournit pas les images du viseur\u00A0: la pose '
          'longue n\'est pas simulée.'
    else if (p.images > images || p.rafalePlafonnee)
      'Pose longue simulée sur ${_decimal(images * dureeImageFlux)}\u00A0s '
          'au plus ($images images du viseur).',
  ];
}

/// Message après l'enregistrement de la simulation dans la galerie.
String messageEnregistrement(ResultatEnregistrement r) => switch (r) {
      ResultatEnregistrement.enregistre =>
        'Simulation enregistrée dans la galerie (Images › SPIPHOTO).',
      ResultatEnregistrement.ancienAndroid =>
        'L\'enregistrement demande Android 10 ou plus. Utilisez Partager.',
      ResultatEnregistrement.echec =>
        'L\'enregistrement n\'a pas pu se faire. Réessayez.',
    };

/// Légende du partage : « Simulation SPIPHOTO : f/8 · 1/125 · ISO 400 ».
String legendePartage(Exposition e) =>
    'Simulation SPIPHOTO : ${libelleOuverture(e.ouverture)} · '
    '${libelleVitesse(e.vitesse)} · ${libelleIso(e.iso)}';

/// Outil d'où viennent les réglages de départ.
enum OrigineReglages { calculateur, profondeur }

/// Rappel, sous les réglages, de leur origine.
String texteOrigine(OrigineReglages origine) => switch (origine) {
      OrigineReglages.calculateur =>
        'Ouverture et vitesse reprises du calculateur, ISO ajusté à '
            'l\'exposition de la photo.',
      OrigineReglages.profondeur =>
        'Ouverture reprise de la profondeur de champ, ISO ajusté à '
            'l\'exposition de la photo.',
    };
