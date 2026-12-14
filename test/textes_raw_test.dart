import 'package:flutter_test/flutter_test.dart';
import 'package:spiphoto_app/interface/outils/textes_raw.dart';

const String nbsp = '\u00A0';
const String fine = '\u202F';

void main() {
  test('niveaux', () {
    expect(libelleNiveaux(8), '8${nbsp}bits$nbsp: 256 niveaux');
    expect(libelleNiveaux(14), '14${nbsp}bits$nbsp: 16${fine}384 niveaux');
    expect(libelleNiveaux(12), '12${nbsp}bits$nbsp: 4${fine}096 niveaux');
  });

  test('saturation', () {
    expect(libelleSaturation(0), 'Aucun photosite saturé');
    expect(
        libelleSaturation(0.004), 'Moins de 1${nbsp}% des photosites saturés');
    expect(libelleSaturation(0.123), '12$nbsp% des photosites saturés');
  });

  test('étapes', () {
    for (final EtapeRaw e in EtapeRaw.values) {
      expect(titreEtape(e), isNotEmpty);
      expect(explicationEtape(e), isNotEmpty);
    }
  });

  test('dématriçage', () {
    expect(nomMethode(MethodeDematricage.voisin), 'Plus proche voisin');
    for (final MethodeDematricage m in MethodeDematricage.values) {
      expect(legendeMethode(m), endsWith('.'));
    }
  });

  test('courbe tonale', () {
    expect(libelleCourbe(0), 'Aucune (linéaire)');
    expect(libelleCourbe(0.5), '50$nbsp%');
    expect(libelleCourbe(1), 'Complète (sRGB)');
    expect(libelleGrisMoyen(0), 'Gris moyen (18$nbsp%) affiché à 46 sur 255');
    expect(libelleGrisMoyen(1), endsWith('à 118 sur 255'));
  });

  test('RAW contre JPEG', () {
    expect(nomFormat(FormatFichier.raw), 'RAW (14${nbsp}bits)');
    expect(explicationEtape(EtapeRaw.rawJpeg), contains('16${fine}384'));
    expect(detailPrise(4), 'Prise surexposée de 1${nbsp}IL${nbsp}1/3');
    expect(detailPrise(-6), 'Prise sous-exposée de 2${nbsp}IL');
    expect(libelleEcretes(0, FormatFichier.raw),
        'Aucun pixel écrêté dans le RAW');
    expect(libelleEcretes(0.4, FormatFichier.jpeg),
        '40$nbsp% des pixels écrêtés dans le JPEG');
  });
}
