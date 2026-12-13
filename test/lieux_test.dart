import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:spiphoto_app/service/outils/lieux.dart';
import 'package:spiphoto_app/service/outils/lieux_service.dart';

String fixture(String nom) => File('test/fixtures/$nom').readAsStringSync();

void main() {
  group('réponses de la Géoplateforme', () {
    test('une commune', () {
      final List<Lieu> lieux = Lieu.depuisGeoplateforme(
          fixture('geoplateforme_forges_les_eaux.json'));
      expect(lieux, hasLength(1));
      final Lieu forges = lieux.single;
      expect(forges.nom, 'Forges-les-Eaux');
      expect(forges.codePostal, '76440');
      expect(forges.departement, 'Seine-Maritime');
      expect(forges.latitude, closeTo(49.61255, 1e-6));
      expect(forges.longitude, closeTo(1.552617, 1e-6));
      expect(forges.estPosition, isFalse);
    });

    test('plusieurs communes, accents gardés', () {
      final List<Lieu> lieux =
          Lieu.depuisGeoplateforme(fixture('geoplateforme_forges.json'));
      expect(lieux, hasLength(8));
      expect(lieux.map((l) => l.nom), contains('Forgès'));
      final Lieu seineEtMarne =
          lieux.firstWhere((l) => l.codePostal == '77130');
      expect(seineEtMarne.departement, 'Seine-et-Marne');
      expect(lieux, contains(LieuxService.lieuParDefaut));
    });

    test('aucun résultat', () {
      expect(Lieu.depuisGeoplateforme(fixture('geoplateforme_vide.json')),
          isEmpty);
    });

    test('réponse inattendue : liste vide ou entrées ignorées', () {
      expect(Lieu.depuisGeoplateforme('{"code":400}'), isEmpty);
      expect(
          Lieu.depuisGeoplateforme(jsonEncode({
            'features': [
              {
                'properties': {'name': 'Sans géométrie'}
              },
              {
                'geometry': {
                  'coordinates': [1.5, 49.6]
                },
                'properties': {'name': 'Bonne'},
              },
            ],
          })).map((l) => l.nom),
          ['Bonne']);
    });
  });

  group('lieux enregistrés', () {
    test('aller-retour JSON', () {
      const Lieu forges = LieuxService.lieuParDefaut;
      final Lieu position = Lieu.position(49.61, 1.55);
      final String json = jsonEncode([forges.toJson(), position.toJson()]);
      final List<Lieu> relus = Lieu.listeDepuisJson(json);
      expect(relus, [forges, position]);
      expect(relus[0].departement, 'Seine-Maritime');
      expect(relus[1].estPosition, isTrue);
    });

    test('préférences absentes ou abîmées : liste vide', () {
      expect(Lieu.listeDepuisJson(null), isEmpty);
      expect(Lieu.listeDepuisJson('pas du json'), isEmpty);
      expect(Lieu.listeDepuisJson('{"nom":"x"}'), isEmpty);
      expect(
          Lieu.listeDepuisJson('[{"nom":"x"},{"nom":"y","lat":1,"lon":2}]')
              .map((l) => l.nom),
          ['y']);
    });

    test('position du téléphone arrondie à environ 1 km', () {
      final Lieu p = Lieu.position(49.613789, 1.548812);
      expect(p.latitude, 49.61);
      expect(p.longitude, 1.55);
      expect(p.nom, isEmpty);
    });

    test('égalité : même commune malgré un léger écart de coordonnées', () {
      const Lieu a =
          Lieu(nom: 'A', codePostal: '1', latitude: 49, longitude: 1);
      const Lieu b =
          Lieu(nom: 'A', codePostal: '1', latitude: 49.0004, longitude: 1);
      const Lieu c =
          Lieu(nom: 'A', codePostal: '2', latitude: 49, longitude: 1);
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a == c, isFalse);
    });
  });

  group('décalage horaire', () {
    test('heure de Paris : changements d\'heure 2026', () {
      // Heure d'été du dimanche 29 mars au dimanche 25 octobre 2026.
      expect(
          Lieu.decalageParis(DateTime(2026, 3, 28)), const Duration(hours: 1));
      expect(
          Lieu.decalageParis(DateTime(2026, 3, 29)), const Duration(hours: 2));
      expect(
          Lieu.decalageParis(DateTime(2026, 10, 24)), const Duration(hours: 2));
      expect(
          Lieu.decalageParis(DateTime(2026, 10, 25)), const Duration(hours: 1));
      expect(
          Lieu.decalageParis(DateTime(2027, 3, 28)), const Duration(hours: 2));
    });

    test('communes et position', () {
      final DateTime hiver = DateTime(2026, 12, 21);
      expect(LieuxService.lieuParDefaut.decalageHoraire(hiver),
          const Duration(hours: 1));
      const Lieu cayenne = Lieu(
          nom: 'Cayenne', codePostal: '97300', latitude: 4.9, longitude: -52.3);
      expect(cayenne.decalageHoraire(hiver), const Duration(hours: -3));
      const Lieu inconnu =
          Lieu(nom: 'X', codePostal: '97500', latitude: 46.8, longitude: -56.2);
      expect(inconnu.decalageHoraire(hiver), isNull);
      expect(Lieu.position(49.6, 1.5).decalageHoraire(hiver), isNull);
    });
  });
}
