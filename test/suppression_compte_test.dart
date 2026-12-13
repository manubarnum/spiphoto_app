import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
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
}
