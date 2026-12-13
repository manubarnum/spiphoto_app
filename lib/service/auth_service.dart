import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:spiphoto_app/service/favorites_service.dart';

/// Exception levée quand un utilisateur se connecte avec un compte Google
/// qui n'appartient PAS au domaine @spiphoto.fr.
class AuthDomainException implements Exception {
  final String message;
  AuthDomainException(this.message);

  @override
  String toString() => message;
}

class AuthService {
  AuthService._internal();
  static final AuthService instance = AuthService._internal();

  // Client OAuth Web (client_type: 3). C'est lui qui sert d'audience pour
  // l'idToken vérifié par Firebase Auth — indispensable pour que
  // GoogleAuthProvider.credential() fonctionne derrière.
  //
  // On ne passe PAS le client Android (client_type: 1) à initialize() :
  // sur Android, le plugin le lit automatiquement depuis
  // google-services.json. Lui donner explicitement le mauvais type de
  // client (Android au lieu de Web) casse la config OAuth avec l'erreur
  // "[28444] Developer console is not set up correctly" — c'était le bug.
  static const String _webClientId =
      '786434708412-nkq6g3n3otukkbtovht2o1sv5oj8mtbl.apps.googleusercontent.com';

  static const String _allowedDomain = 'spiphoto.fr';

  final FirebaseAuth _firebaseAuth = FirebaseAuth.instance;

  // ── v7 : singleton fourni par le package, plus de constructeur direct ──
  final GoogleSignIn _googleSignIn = GoogleSignIn.instance;

  bool _initialized = false;

  /// Doit être appelée une seule fois avant tout usage de _googleSignIn
  /// (authenticate, signOut, etc.). C'est LE changement principal de la v7 :
  /// initialize() est asynchrone et obligatoire — contrairement à v6 où
  /// tout se faisait implicitement au premier appel.
  ///
  /// Appelée depuis main.dart au démarrage de l'app (avant runApp, ou juste
  /// après Firebase.initializeApp()).
  Future<void> initialize() async {
    if (_initialized) return;
    await _googleSignIn.initialize(serverClientId: _webClientId);
    _initialized = true;
  }

  Stream<User?> get authStateChanges => _firebaseAuth.authStateChanges();
  User? get currentUser => _firebaseAuth.currentUser;

  /// Lance le flux de connexion Google complet :
  /// 1. Ouvre le sélecteur de compte (Credential Manager en v7)
  /// 2. Vérifie que l'email se termine bien par @spiphoto.fr
  /// 3. Connecte l'utilisateur à Firebase Auth avec ce compte
  ///
  /// Différence clé avec v6 : authenticate() lève une GoogleSignInException
  /// en cas d'annulation (code .canceled) au lieu de retourner null.
  /// On distingue ce cas pour ne PAS le traiter comme une vraie erreur.
  Future<User?> signInWithGoogle() async {
    if (!_initialized) {
      throw StateError(
        'AuthService.initialize() doit être appelé avant signInWithGoogle() '
        '(normalement fait dans main.dart au démarrage).',
      );
    }

    final GoogleSignInAccount googleUser;
    try {
      googleUser = await _googleSignIn.authenticate();
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        // L'utilisateur a fermé le sélecteur sans choisir de compte :
        // ce n'est pas une erreur, on retourne simplement null comme en v6.
        return null;
      }
      // Toute autre exception (ex. ApiException 10 sous-jacente) remonte
      // telle quelle pour être affichée par l'appelant.
      rethrow;
    }

    final email = googleUser.email;
    if (!email.toLowerCase().endsWith('@$_allowedDomain')) {
      await _googleSignIn.signOut();
      throw AuthDomainException(
        'Seuls les comptes @$_allowedDomain peuvent se connecter.',
      );
    }

    // v7 : .authentication est maintenant un getter SYNCHRONE (plus de
    // await) et ne fournit plus que l'idToken — l'accessToken doit être
    // demandé séparément via authorizationClient si besoin. Pour Firebase
    // Auth, l'idToken seul suffit.
    final GoogleSignInAuthentication googleAuth = googleUser.authentication;

    if (googleAuth.idToken == null) {
      throw AuthDomainException('Impossible de récupérer le jeton Google.');
    }

    final credential = GoogleAuthProvider.credential(
      idToken: googleAuth.idToken,
    );
    final userCredential = await _firebaseAuth.signInWithCredential(credential);
    return userCredential.user;
  }

  /// Connexion Google pour les écrans : renvoie null en cas de succès, ou le
  /// message d'erreur à afficher. L'affichage reste à la charge de la vue.
  Future<String?> connecterAvecGoogle() async {
    try {
      await signInWithGoogle();
      return null;
    } on AuthDomainException catch (e) {
      return e.message;
    } catch (e) {
      debugPrint('DEBUG AUTH ERROR: $e');
      return 'Échec de la connexion. Réessaie.';
    }
  }

  Future<void> signOut() async {
    await _firebaseAuth.signOut();
    await _googleSignIn.signOut();
  }

  /// Supprime le compte du membre connecté (exigence du Play Store) :
  /// 1. confirmation Google : le membre choisit à nouveau son compte, qui
  ///    doit être celui connecté. Faite AVANT toute suppression, elle évite
  ///    l'erreur « connexion récente requise » une fois les favoris effacés ;
  /// 2. suppression de tous ses favoris et de son nom dans les fiches du
  ///    Club (relus sur le serveur : rien n'est effacé hors ligne) ;
  /// 3. suppression du compte Firebase Auth (nouvelle confirmation Google
  ///    si Firebase l'exige encore) ;
  /// 4. déconnexion Google avec retrait de l'autorisation donnée à l'appli.
  /// Le compte Google @spiphoto.fr lui-même n'est pas touché. Le résultat
  /// dit où l'opération s'est arrêtée ; les messages sont écrits par la vue.
  Future<ResultatSuppression> supprimerCompte() async {
    final User? user = _firebaseAuth.currentUser;
    if (user == null) return ResultatSuppression.nonConnecte;

    // 1. Confirmation Google.
    try {
      final resultat = await _reauthentifier(user);
      if (resultat != null) return resultat;
    } catch (e) {
      debugPrint('Suppression du compte, confirmation : $e');
      return resultatPourErreur(e);
    }

    // 2. Favoris et nom dans le Club.
    try {
      final restants =
          await FavoritesService.instance.supprimerTousMesFavoris();
      if (restants > 0) return ResultatSuppression.favorisRestants;
    } catch (e) {
      // Échec de la relecture initiale : rien n'a été supprimé.
      debugPrint('Suppression du compte, favoris : $e');
      return resultatPourErreur(e);
    }

    // 3. Compte Firebase.
    try {
      await _supprimerUtilisateur(user);
    } catch (e) {
      debugPrint('Suppression du compte, compte Firebase : $e');
      return ResultatSuppression.compteNonSupprime;
    }

    // 4. Google Sign-In : le compte Firebase n'existe plus, un échec ici
    // n'empêche pas la suppression d'être faite.
    try {
      await _googleSignIn.disconnect();
    } catch (e) {
      debugPrint('Suppression du compte, déconnexion Google : $e');
      await _googleSignIn.signOut().catchError((_) {});
    }
    return ResultatSuppression.reussie;
  }

  // Supprime le compte Firebase ; si Firebase exige une connexion récente,
  // redemande la confirmation Google puis réessaie une fois.
  Future<void> _supprimerUtilisateur(User user) async {
    try {
      await user.delete();
    } on FirebaseAuthException catch (e) {
      if (e.code != 'requires-recent-login') rethrow;
      final resultat = await _reauthentifier(user);
      if (resultat != null) throw StateError('Confirmation refusée : $resultat');
      await user.delete();
    }
  }

  // Ouvre le sélecteur Google et confirme l'identité du membre auprès de
  // Firebase. Renvoie null si c'est fait, sinon la raison de l'arrêt
  // (annulation, autre compte choisi). Les autres erreurs remontent.
  Future<ResultatSuppression?> _reauthentifier(User user) async {
    final GoogleSignInAccount googleUser;
    try {
      googleUser = await _googleSignIn.authenticate();
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        return ResultatSuppression.annulee;
      }
      rethrow;
    }

    if (googleUser.email.toLowerCase() != user.email?.toLowerCase()) {
      return ResultatSuppression.autreCompte;
    }

    final String? idToken = googleUser.authentication.idToken;
    if (idToken == null) {
      throw AuthDomainException('Impossible de récupérer le jeton Google.');
    }
    try {
      await user.reauthenticateWithCredential(
          GoogleAuthProvider.credential(idToken: idToken));
    } on FirebaseAuthException catch (e) {
      if (e.code == 'user-mismatch') return ResultatSuppression.autreCompte;
      rethrow;
    }
    return null;
  }

  /// Résultat d'une erreur survenue AVANT toute suppression : hors ligne ou
  /// erreur quelconque.
  @visibleForTesting
  static ResultatSuppression resultatPourErreur(Object erreur) {
    const codesReseau = {'unavailable', 'network-request-failed'};
    if (erreur is FirebaseException && codesReseau.contains(erreur.code)) {
      return ResultatSuppression.horsLigne;
    }
    return ResultatSuppression.erreur;
  }
}

/// Issue de [AuthService.supprimerCompte].
enum ResultatSuppression {
  /// Compte, favoris et nom supprimés ; le membre est déconnecté.
  reussie,

  /// Personne n'est connecté : rien à supprimer.
  nonConnecte,

  /// Le membre a fermé le sélecteur Google : rien n'a été supprimé.
  annulee,

  /// Le compte Google choisi n'est pas celui connecté : rien n'a été
  /// supprimé.
  autreCompte,

  /// Pas de réseau : rien n'a été supprimé.
  horsLigne,

  /// Erreur avant toute suppression : rien n'a été supprimé.
  erreur,

  /// Une partie des favoris a été supprimée, pas tous : le compte est
  /// conservé, le membre peut réessayer.
  favorisRestants,

  /// Favoris et nom supprimés, mais le compte existe encore : le membre
  /// peut réessayer.
  compteNonSupprime,
}
