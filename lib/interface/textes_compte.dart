import 'package:spiphoto_app/service/auth_service.dart';

/// Textes de la suppression du compte (panneau « Mon compte »).
const String titreConfirmationSuppression = 'Supprimer mon compte\u00A0?';

const String texteConfirmationSuppression =
    'Votre compte, votre nom et tous vos favoris seront supprimés '
    'définitivement. Votre compte Google @spiphoto.fr n\'est pas concerné.';

/// Message à afficher après [AuthService.supprimerCompte] ; null quand il
/// n'y a rien à dire (le membre a fermé la fenêtre Google). [email] est
/// l'adresse du compte connecté, rappelée si un autre compte a été choisi.
String? messageSuppression(ResultatSuppression resultat, {String? email}) {
  switch (resultat) {
    case ResultatSuppression.reussie:
      return 'Votre compte a été supprimé.';
    case ResultatSuppression.annulee:
      return null;
    case ResultatSuppression.nonConnecte:
      return 'Vous n\'êtes plus connecté\u00A0: aucun compte à supprimer.';
    case ResultatSuppression.autreCompte:
      final String compte = email ?? 'le compte connecté';
      return 'Pour confirmer, choisissez $compte dans la fenêtre Google. '
          'Rien n\'a été supprimé.';
    case ResultatSuppression.horsLigne:
      return 'Pas de connexion Internet. Rien n\'a été supprimé\u00A0; '
          'réessayez une fois connecté.';
    case ResultatSuppression.erreur:
      return 'La suppression n\'a pas pu commencer. Rien n\'a été '
          'supprimé\u00A0; réessayez plus tard.';
    case ResultatSuppression.favorisRestants:
      return 'Une partie de vos favoris n\'a pas pu être supprimée. Votre '
          'compte est conservé\u00A0: réessayez pour terminer la suppression.';
    case ResultatSuppression.compteNonSupprime:
      return 'Vos favoris et votre nom ont été supprimés, mais pas votre '
          'compte. Réessayez pour terminer la suppression.';
  }
}

/// Vrai si le message doit rester affiché jusqu'à ce que le membre le
/// ferme (échec, partiel ou non) ; la réussite passe par un bandeau.
bool suppressionEchouee(ResultatSuppression resultat) =>
    resultat != ResultatSuppression.reussie &&
    resultat != ResultatSuppression.annulee;
