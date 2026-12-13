import 'package:extended_image/extended_image.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:spiphoto_app/interface/textes_compte.dart';
import 'package:spiphoto_app/spi_colors.dart';
import 'package:spiphoto_app/service/auth_service.dart';
import 'package:spiphoto_app/service/theme_service.dart';

/// Ouvre le panneau « Mon compte » depuis l'icône utilisateur de la barre
/// d'accueil. [onMesFavoris] bascule sur l'onglet Mes favoris ; [onAccueil]
/// ramène à l'accueil après la suppression du compte.
Future<void> afficherCompte(BuildContext context,
    {VoidCallback? onMesFavoris, VoidCallback? onAccueil}) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    // Fond lu dans bottomSheetTheme (main.dart) et non figé ici : il suit
    // ainsi la bascule jour / nuit faite depuis le panneau ouvert.
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
    ),
    builder: (_) =>
        _PanneauCompte(onMesFavoris: onMesFavoris, onAccueil: onAccueil),
  );
}

// ─────────────────────────────────────────────────────────────────────────────
// PANNEAU « MON COMPTE » — suit l'état de connexion en temps réel
// ─────────────────────────────────────────────────────────────────────────────
class _PanneauCompte extends StatefulWidget {
  final VoidCallback? onMesFavoris;
  final VoidCallback? onAccueil;

  const _PanneauCompte({this.onMesFavoris, this.onAccueil});

  @override
  State<_PanneauCompte> createState() => _PanneauCompteState();
}

class _PanneauCompteState extends State<_PanneauCompte> {
  bool _connexionEnCours = false;
  bool _suppressionEnCours = false;

  Future<void> _seConnecter() async {
    final ScaffoldMessengerState messager = ScaffoldMessenger.of(context);
    setState(() => _connexionEnCours = true);
    // En cas de succès, le StreamBuilder bascule sur la vue connectée.
    final String? erreur = await AuthService.instance.connecterAvecGoogle();
    if (erreur != null) {
      messager.showSnackBar(SnackBar(content: Text(erreur)));
    }
    if (mounted) setState(() => _connexionEnCours = false);
  }

  // Confirmation, puis suppression du compte. Réussite : panneau fermé,
  // retour à l'accueil (non connecté) et bandeau de confirmation. Échec :
  // message gardé à l'écran, car il peut rester des données ou le compte.
  Future<void> _supprimerCompte(User user) async {
    final bool? confirme = await showDialog<bool>(
      context: context,
      builder: (contexte) => AlertDialog(
        title: const Text(titreConfirmationSuppression),
        content: const Text(texteConfirmationSuppression),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(contexte, false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(contexte, true),
            style: TextButton.styleFrom(foregroundColor: contexte.spi.alerte),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (confirme != true || !mounted) return;

    final ScaffoldMessengerState messager = ScaffoldMessenger.of(context);
    final NavigatorState navigateur = Navigator.of(context);
    final String? email = user.email;
    setState(() => _suppressionEnCours = true);
    final ResultatSuppression resultat =
        await AuthService.instance.supprimerCompte();
    if (mounted) setState(() => _suppressionEnCours = false);

    final String? message = messageSuppression(resultat, email: email);
    if (message == null) return;
    if (!suppressionEchouee(resultat)) {
      if (mounted) navigateur.pop();
      widget.onAccueil?.call();
      messager.showSnackBar(SnackBar(content: Text(message)));
    } else if (mounted) {
      await showDialog<void>(
        context: context,
        builder: (contexte) => AlertDialog(
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(contexte),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    } else {
      messager.showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: StreamBuilder<User?>(
        stream: AuthService.instance.authStateChanges,
        initialData: AuthService.instance.currentUser,
        builder: (context, snapshot) {
          final User? user = snapshot.data;
          return user == null ? _vueDeconnectee() : _vueConnectee(user);
        },
      ),
    );
  }

  Widget _vueConnectee(User user) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ── Identité ─────────────────────────────────────────────────────
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: context.spi.surfaceElevee,
                backgroundImage: user.photoURL != null
                    ? ExtendedNetworkImageProvider(user.photoURL!, cache: true)
                    : null,
                child: user.photoURL == null
                    ? Icon(Icons.person,
                        size: 26, color: context.spi.encreSecondaire)
                    : null,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.displayName ?? 'Mon compte',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.spi.encre,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (user.email != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        user.email!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: context.spi.encreSecondaire,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        const _Separateur(),
        _LigneCompte(
          icone: Icons.favorite_border,
          libelle: 'Mes favoris',
          onTap: () {
            Navigator.pop(context);
            widget.onMesFavoris?.call();
          },
        ),
        const _Separateur(),
        _ligneTheme(),
        const _Separateur(),
        _LigneCompte(
          icone: Icons.logout,
          libelle: 'Se déconnecter',
          onTap: _suppressionEnCours
              ? null
              : () {
                  Navigator.pop(context);
                  AuthService.instance.signOut();
                },
        ),
        const _Separateur(),
        _LigneCompte(
          icone: Icons.delete_forever_outlined,
          libelle: _suppressionEnCours
              ? 'Suppression du compte…'
              : 'Supprimer mon compte',
          couleur: context.spi.alerte,
          enCours: _suppressionEnCours,
          onTap: _suppressionEnCours ? null : () => _supprimerCompte(user),
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _vueDeconnectee() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _connexion(),
        const _Separateur(),
        _ligneTheme(),
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _connexion() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.account_circle_outlined,
              color: context.spi.accent, size: 48),
          const SizedBox(height: 12),
          Text(
            'Mon compte',
            style: TextStyle(
              color: context.spi.encre,
              fontSize: 18,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Connectez-vous pour enregistrer vos photos favorites.',
            textAlign: TextAlign.center,
            style: TextStyle(color: context.spi.encreSecondaire, fontSize: 13),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton.icon(
              onPressed: _connexionEnCours ? null : _seConnecter,
              icon: _connexionEnCours
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: SpiColors.texte),
                    )
                  : const Icon(Icons.login),
              label: Text(_connexionEnCours
                  ? 'Connexion...'
                  : 'Se connecter avec Google'),
              style: ElevatedButton.styleFrom(
                backgroundColor: SpiColors.olive,
                foregroundColor: SpiColors.texte,
                shape: const StadiumBorder(),
                textStyle: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Jour / nuit : indépendant du compte, proposé connecté ou non. Mêmes
  // libellés et icônes que la bascule du site (soleil « Jour » la nuit,
  // lune « Nuit » le jour). Le panneau reste ouvert pour voir l'effet.
  Widget _ligneTheme() {
    final bool sombre = Theme.of(context).brightness == Brightness.dark;
    return _LigneCompte(
      icone: sombre ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
      libelle: sombre ? 'Mode jour' : 'Mode nuit',
      onTap: () => ThemeService.instance.basculer(sombreAffiche: sombre),
    );
  }
}

class _LigneCompte extends StatelessWidget {
  final IconData icone;
  final String libelle;
  final VoidCallback? onTap;

  /// Couleur de l'icône et du libellé (par défaut celles du thème).
  final Color? couleur;

  /// Remplace l'icône par une roue d'attente.
  final bool enCours;

  const _LigneCompte({
    required this.icone,
    required this.libelle,
    required this.onTap,
    this.couleur,
    this.enCours = false,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
        child: Row(
          children: [
            enCours
                ? SizedBox.square(
                    dimension: 22,
                    child: Padding(
                      padding: const EdgeInsets.all(2),
                      child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: couleur ?? context.spi.encreSecondaire),
                    ),
                  )
                : Icon(icone,
                    color: couleur ?? context.spi.encreSecondaire, size: 22),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                libelle,
                style: TextStyle(
                  color: couleur ?? context.spi.encre,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Separateur extends StatelessWidget {
  const _Separateur();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 1,
      margin: const EdgeInsets.symmetric(horizontal: 16),
      color: context.spi.surfaceElevee,
    );
  }
}
