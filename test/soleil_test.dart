import 'package:flutter_test/flutter_test.dart';
import 'package:spiphoto_app/service/outils/soleil.dart';

// Valeurs de référence calculées avec la bibliothèque Python astral 3.2
// (algorithme NOAA, mêmes hauteurs : dorée +6/−4, bleue −4/−6, lever
// −0,833), en UTC pour que les tests ne dépendent pas du fuseau de la
// machine.

const double forgesLat = 49.6125;
const double forgesLon = 1.5442;
const double tromsoLat = 69.6496;
const double tromsoLon = 18.9560;

const Duration tolerance = Duration(minutes: 2);

/// Vérifie que [reel] (n'importe quel fuseau) est à ±2 min de [attendu]
/// (« HH:MM:SS » UTC le jour [jour]).
void proche(DateTime? reel, String jour, String attendu) {
  expect(reel, isNotNull, reason: 'attendu $attendu');
  final DateTime ref = DateTime.parse('${jour}T${attendu}Z');
  final Duration ecart = reel!.toUtc().difference(ref).abs();
  expect(ecart <= tolerance, isTrue,
      reason: 'obtenu ${reel.toUtc()}, attendu $ref (écart $ecart)');
}

void creneauProche(Creneau? c, String jour, String debut, String fin) {
  expect(c, isNotNull, reason: 'créneau $debut-$fin attendu');
  proche(c!.debut, jour, debut);
  proche(c.fin, jour, fin);
}

/// Cas complet : lever, coucher, quatre créneaux et azimuts.
void journee(
  String jour, {
  required String lever,
  required String coucher,
  required List<String> bleueMatin,
  required List<String> doreeMatin,
  required List<String> doreeSoir,
  required List<String> bleueSoir,
  required double azimutLever,
  required double azimutCoucher,
  double latitude = forgesLat,
  double longitude = forgesLon,
}) {
  final CreneauxLumiere c =
      creneaux(DateTime.parse(jour), latitude, longitude);
  proche(c.lever, jour, lever);
  proche(c.coucher, jour, coucher);
  creneauProche(c.bleueMatin, jour, bleueMatin[0], bleueMatin[1]);
  creneauProche(c.doreeMatin, jour, doreeMatin[0], doreeMatin[1]);
  creneauProche(c.doreeSoir, jour, doreeSoir[0], doreeSoir[1]);
  creneauProche(c.bleueSoir, jour, bleueSoir[0], bleueSoir[1]);
  expect(c.azimutLever, closeTo(azimutLever, 0.5));
  expect(c.azimutCoucher, closeTo(azimutCoucher, 0.5));
}

void main() {
  group('Forges-les-Eaux', () {
    test('équinoxe de printemps', () {
      journee('2026-03-20',
          lever: '05:57:07',
          coucher: '18:06:19',
          bleueMatin: ['05:24:35', '05:36:48'],
          doreeMatin: ['05:36:48', '06:38:13'],
          doreeSoir: ['17:25:08', '18:26:42'],
          bleueSoir: ['18:26:42', '18:38:57'],
          azimutLever: 89.3,
          azimutCoucher: 271.0);
    });

    test('solstice d\'été', () {
      journee('2026-06-21',
          lever: '03:46:47',
          coucher: '20:04:29',
          bleueMatin: ['03:01:58', '03:19:33'],
          doreeMatin: ['03:19:33', '04:36:35'],
          doreeSoir: ['19:14:41', '20:31:44'],
          bleueSoir: ['20:31:44', '20:49:18'],
          azimutLever: 50.9,
          azimutCoucher: 309.1);
    });

    test('équinoxe d\'automne', () {
      journee('2026-09-23',
          lever: '05:41:51',
          coucher: '17:49:38',
          bleueMatin: ['05:09:13', '05:21:28'],
          doreeMatin: ['05:21:28', '06:23:02'],
          doreeSoir: ['17:08:32', '18:09:58'],
          bleueSoir: ['18:09:58', '18:22:11'],
          azimutLever: 89.2,
          azimutCoucher: 270.5);
    });

    test('solstice d\'hiver', () {
      journee('2026-12-21',
          lever: '07:48:14',
          coucher: '15:55:33',
          bleueMatin: ['07:09:23', '07:23:34'],
          doreeMatin: ['07:23:34', '08:43:38'],
          doreeSoir: ['15:00:09', '16:20:12'],
          bleueSoir: ['16:20:12', '16:34:23'],
          azimutLever: 126.7,
          azimutCoucher: 233.3);
    });

    test('durées et ordre des créneaux', () {
      final CreneauxLumiere c =
          creneaux(DateTime(2026, 12, 21), forgesLat, forgesLon);
      expect(c.bleueMatin!.fin, c.doreeMatin!.debut);
      expect(c.doreeSoir!.fin, c.bleueSoir!.debut);
      expect(c.doreeMatin!.duree.inMinutes, closeTo(80, 2));
      expect(c.lever!.isAfter(c.doreeMatin!.debut), isTrue);
      expect(c.lever!.isBefore(c.doreeMatin!.fin), isTrue);
      expect(c.midiSolaire.isAfter(c.lever!), isTrue);
      expect(c.hauteurMidi, closeTo(90 - forgesLat - 23.44, 0.1));
    });
  });

  group('position du soleil', () {
    test('hauteur au lever et azimut cohérents', () {
      final CreneauxLumiere c =
          creneaux(DateTime(2026, 6, 21), forgesLat, forgesLon);
      final PositionSoleil p = positionSoleil(c.lever!, forgesLat, forgesLon);
      expect(p.hauteur, closeTo(hauteurLever, 0.05));
      expect(p.azimut, closeTo(c.azimutLever!, 0.2));
    });

    test('au plus haut vers le sud à midi solaire', () {
      final CreneauxLumiere c =
          creneaux(DateTime(2026, 3, 20), forgesLat, forgesLon);
      final PositionSoleil p =
          positionSoleil(c.midiSolaire, forgesLat, forgesLon);
      expect(p.azimut, closeTo(180, 0.5));
      expect(p.hauteur, closeTo(c.hauteurMidi, 0.05));
    });
  });

  group('régions polaires (Tromsø)', () {
    test('équinoxe : journée complète', () {
      journee('2026-03-20',
          latitude: tromsoLat,
          longitude: tromsoLon,
          lever: '04:44:22',
          coucher: '17:01:02',
          bleueMatin: ['03:43:06', '04:06:21'],
          doreeMatin: ['04:06:21', '06:01:35'],
          doreeSoir: ['15:43:27', '17:39:19'],
          bleueSoir: ['17:39:19', '18:02:47'],
          azimutLever: 88.3,
          azimutCoucher: 272.2);
    });

    test('nuit polaire : ni lever ni coucher, lumière dorée toute la '
        'journée', () {
      const String jour = '2026-12-21';
      final CreneauxLumiere c =
          creneaux(DateTime.parse(jour), tromsoLat, tromsoLon);
      expect(c.lever, isNull);
      expect(c.coucher, isNull);
      expect(c.azimutLever, isNull);
      expect(c.azimutCoucher, isNull);
      // Le soleil culmine vers −3° : entre −4° et +6° autour de midi.
      expect(c.hauteurMidi, closeTo(-3.09, 0.1));
      // Bornes à −6° : heures d'astral.
      proche(c.bleueMatin!.debut, jour, '08:29:57');
      proche(c.bleueSoir!.fin, jour, '12:54:28');
      // Bornes à −4°, que le soleil frôle : un centième de degré y décale
      // l'heure de plusieurs minutes, et astral s'écarte de 3 min (sa propre
      // hauteur, à son heure, vaut −4,08°). On vérifie donc la hauteur.
      for (final DateTime t in [c.bleueMatin!.fin, c.bleueSoir!.debut]) {
        expect(positionSoleil(t, tromsoLat, tromsoLon).hauteur,
            closeTo(hauteurDoreeBas, 0.01));
      }
      expect(c.doreeMatin!.debut, c.bleueMatin!.fin);
      expect(c.doreeMatin!.fin, c.midiSolaire);
      expect(c.doreeSoir!.debut, c.midiSolaire);
      expect(c.doreeSoir!.fin, c.bleueSoir!.debut);
    });

    test('soleil de minuit : ni lever ni coucher, ni heure bleue', () {
      final CreneauxLumiere c =
          creneaux(DateTime(2026, 6, 21), tromsoLat, tromsoLon);
      expect(c.lever, isNull);
      expect(c.coucher, isNull);
      expect(c.bleueMatin, isNull);
      expect(c.bleueSoir, isNull);
      // Au plus bas vers +3° : lumière dorée autour de minuit.
      expect(c.doreeMatin, isNotNull);
      expect(c.doreeSoir, isNotNull);
    });

    test('pôle Nord en hiver : rien n\'est atteint', () {
      final CreneauxLumiere c = creneaux(DateTime(2026, 12, 21), 89, 0);
      expect(c.lever, isNull);
      expect(c.coucher, isNull);
      expect(c.bleueMatin, isNull);
      expect(c.doreeMatin, isNull);
      expect(c.doreeSoir, isNull);
      expect(c.bleueSoir, isNull);
    });

    test('pôle Nord en été : soleil toujours haut, aucun créneau', () {
      final CreneauxLumiere c = creneaux(DateTime(2026, 6, 21), 89, 0);
      expect(c.lever, isNull);
      expect(c.doreeMatin, isNull);
      expect(c.doreeSoir, isNull);
    });
  });
}
