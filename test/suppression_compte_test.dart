import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spiphoto_app/interface/textes_compte.dart';
import 'package:spiphoto_app/service/auth_service.dart';

void main() {
  group('resultatPourErreur', () {
    test('Firestore hors ligne', () {
      expect(
        AuthService.resultatPourErreur(
            FirebaseException(plugin: 'cloud_firestore', code: 'unavailable')),
        ResultatSuppression.horsLigne,
      );
    });

    test('Firebase Auth sans réseau', () {
      expect(
        AuthService.resultatPourErreur(FirebaseException(
            plugin: 'firebase_auth', code: 'network-request-failed')),
        ResultatSuppression.horsLigne,
      );
    });

    test('lecture refusée', () {
      expect(
        AuthService.resultatPourErreur(FirebaseException(
            plugin: 'cloud_firestore', code: 'permission-denied')),
        ResultatSuppression.erreur,
      );
    });

    test('erreur quelconque', () {
      expect(AuthService.resultatPourErreur(StateError('?')),
          ResultatSuppression.erreur);
    });
  });

  group('messageSuppression', () {
    test('un message pour chaque issue sauf l\'annulation', () {
      for (final r in ResultatSuppression.values) {
        final m = messageSuppression(r);
        if (r == ResultatSuppression.annulee) {
          expect(m, isNull);
        } else {
          expect(m, isNotEmpty, reason: r.name);
        }
      }
    });

    test('autre compte : rappelle l\'adresse connectée', () {
      expect(
        messageSuppression(ResultatSuppression.autreCompte,
            email: 'jean@spiphoto.fr'),
        contains('jean@spiphoto.fr'),
      );
      expect(messageSuppression(ResultatSuppression.autreCompte),
          contains('le compte connecté'));
    });

    test('rien de supprimé : le message le dit', () {
      for (final r in [
        ResultatSuppression.autreCompte,
        ResultatSuppression.horsLigne,
        ResultatSuppression.erreur,
      ]) {
        expect(messageSuppression(r), contains('Rien n\'a été supprimé'),
            reason: r.name);
      }
    });

    test('échec partiel : invite à réessayer', () {
      for (final r in [
        ResultatSuppression.favorisRestants,
        ResultatSuppression.compteNonSupprime,
      ]) {
        expect(messageSuppression(r), matches(RegExp('[Rr]éessayez')),
            reason: r.name);
      }
    });

    test('espaces insécables avant : et ;', () {
      for (final r in ResultatSuppression.values) {
        final m = messageSuppression(r) ?? '';
        expect(RegExp(r' [:;?]').hasMatch(m), isFalse, reason: r.name);
      }
      expect(titreConfirmationSuppression, endsWith('\u00A0?'));
    });

    test('seules la réussite et l\'annulation ne sont pas des échecs', () {
      expect(
        ResultatSuppression.values.where((r) => !suppressionEchouee(r)),
        {ResultatSuppression.reussie, ResultatSuppression.annulee},
      );
    });
  });
}
