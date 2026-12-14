import 'package:flutter_test/flutter_test.dart';
import 'package:spiphoto_app/interface/outils/textes_balance.dart';
import 'package:spiphoto_app/service/outils/balance_blancs.dart';

const String nbsp = '\u00A0';
const String fine = '\u202F';

void main() {
  test('kelvins', () {
    expect(libelleKelvin(5500), '5${fine}500${nbsp}K');
    expect(libelleKelvin(10000), '10${fine}000${nbsp}K');
    expect(libelleKelvin(1900), '1${fine}900${nbsp}K');
    expect(libelleKelvin(4050), '4${fine}050${nbsp}K');
  });

  test('préréglages', () {
    expect(lumiereDe(5500), Lumiere.soleil);
    expect(lumiereDe(4300), isNull);
    expect(nomLumiere(Lumiere.neon), 'Néon');
  });

  test('message de dominante', () {
    expect(
        messageBalance(5500, 3200),
        'Réglage ampoule (3${fine}200${nbsp}K) en plein soleil '
        '(5${fine}500${nbsp}K)${nbsp}: la photo bleuit.');
    expect(
        messageBalance(3200, 5500),
        'Réglage soleil (5${fine}500${nbsp}K) sous une ampoule '
        '(3${fine}200${nbsp}K)${nbsp}: la photo vire à l\'orange.');
    expect(
        messageBalance(4300, 7500),
        'Réglage ombre (7${fine}500${nbsp}K) sous une lumière à '
        '4${fine}300${nbsp}K${nbsp}: la photo vire à l\'orange.');
    expect(messageBalance(5500, 5550), contains('restent blancs'));
    expect(explicationBalance(5500, 5550), isNull);
    expect(explicationBalance(5500, 3200), contains('ajoute du bleu'));
  });

  test('teinte', () {
    expect(messageTeinte(0.5, 0), contains('magenta'));
    expect(messageTeinte(0, 0.5), contains('vers le vert'));
    expect(messageTeinte(0.5, 0.4), isNull);
  });

  test('teinte du réglage', () {
    expect(libelleTeinte(0), 'Neutre');
    expect(libelleTeinte(0.04), 'Neutre');
    expect(libelleTeinte(0.5), 'Magenta 5');
    expect(libelleTeinte(-0.3), 'Vert 3');
  });

  test('défi', () {
    expect(libelleManche(2), 'Manche 2 sur 5');
    expect(libelleMireds(1.2), '1${nbsp}mired');
    expect(libelleMireds(12.4), '12${nbsp}mireds');
    expect(
        resultatManche(4000, 5000),
        'Lumière cachée 4${fine}000${nbsp}K, votre réglage '
        '5${fine}000${nbsp}K${nbsp}: 1${fine}000${nbsp}K d\'écart '
        '(50${nbsp}mireds).');
    expect(resultatManche(4000, 4000), endsWith('dans le mille${nbsp}!'));
    expect(libelleScore(14.3), 'Écart moyen${nbsp}: 14${nbsp}mireds');
  });

  test('pipette', () {
    expect(
        messagePipette(6600),
        'Lumière estimée${nbsp}: environ 6${fine}600${nbsp}K, si '
        'l\'appareil était réglé sur soleil (5${fine}500${nbsp}K).');
  });
}
