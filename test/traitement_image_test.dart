import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:spiphoto_app/service/outils/traitement_image.dart';

// Image RGB dont chaque pixel vaut [f](x, y) sur les trois canaux.
ImageRgb motif(int l, int h, int Function(int x, int y) f) {
  final Uint8List o = Uint8List(l * h * 3);
  for (int y = 0; y < h; y++) {
    for (int x = 0; x < l; x++) {
      o.fillRange((y * l + x) * 3, (y * l + x) * 3 + 3, f(x, y));
    }
  }
  return ImageRgb(l, h, o);
}

int pixel(ImageRgb i, int x, int y) => i.octets[(y * i.largeur + x) * 3];

// Image du viseur grise uniforme de luminance [y] (U = V = 128).
ImageFlux fluxGris(int l, int h, int y, {int pasUV = 1}) {
  final int ligneUV = (l ~/ 2) * pasUV;
  return ImageFlux(
    largeur: l,
    hauteur: h,
    y: Uint8List(l * h)..fillRange(0, l * h, y),
    u: Uint8List(ligneUV * h ~/ 2)..fillRange(0, ligneUV * h ~/ 2, 128),
    v: Uint8List(ligneUV * h ~/ 2)..fillRange(0, ligneUV * h ~/ 2, 128),
    ligneY: l,
    ligneUV: ligneUV,
    pasUV: pasUV,
  );
}

void main() {
  group('tableGain', () {
    test('gain 1 : identité', () {
      final t = tableGain(1);
      for (int i = 0; i < 256; i++) {
        expect(t[i], i);
      }
    });

    test('gain 2 : plus clair, noir et blanc gardés', () {
      final t = tableGain(2);
      expect(t[0], 0);
      expect(t[255], 255);
      expect(t[118], greaterThan(150)); // gris moyen +1 IL
      for (int i = 1; i < 255; i++) {
        expect(t[i], greaterThanOrEqualTo(i));
      }
    });

    test('gain 1/2 : plus sombre', () {
      final t = tableGain(0.5);
      expect(t[255], lessThan(200));
      expect(t[0], 0);
    });
  });

  group('tourner', () {
    // 3 × 2 : pixels numérotés 0 1 2 / 3 4 5.
    final ImageRgb image = motif(3, 2, (x, y) => y * 3 + x);

    test('90° horaire', () {
      final r = tourner(image, 90);
      expect((r.largeur, r.hauteur), (2, 3));
      expect([
        for (int y = 0; y < 3; y++)
          for (int x = 0; x < 2; x++) pixel(r, x, y)
      ], [
        3,
        0,
        4,
        1,
        5,
        2
      ]);
    });

    test('270° horaire', () {
      final r = tourner(image, 270);
      expect([
        for (int y = 0; y < 3; y++)
          for (int x = 0; x < 2; x++) pixel(r, x, y)
      ], [
        2,
        5,
        1,
        4,
        0,
        3
      ]);
    });

    test('180°', () {
      final r = tourner(image, 180);
      expect([
        for (int y = 0; y < 2; y++)
          for (int x = 0; x < 3; x++) pixel(r, x, y)
      ], [
        5,
        4,
        3,
        2,
        1,
        0
      ]);
    });

    test('quatre quarts de tour : image d\'origine', () {
      ImageRgb r = image;
      for (int i = 0; i < 4; i++) {
        r = tourner(r, 90);
      }
      expect(r.octets, image.octets);
    });
  });

  group('moyenneFlux', () {
    test('gris : niveaux BT.601 plage réduite', () {
      final m = moyenneFlux([fluxGris(4, 4, 16)]);
      expect(m.octets.every((o) => o == 0), isTrue);
      final blanc = moyenneFlux([fluxGris(4, 4, 235)]);
      expect(blanc.octets.every((o) => o == 255), isTrue);
    });

    test('moyenne de deux images', () {
      final m = moyenneFlux([fluxGris(4, 2, 16), fluxGris(4, 2, 235)]);
      expect(m.octets.every((o) => o == 128), isTrue);
    });

    test('plans U et V entrelacés', () {
      final m = moyenneFlux([fluxGris(4, 2, 126, pasUV: 2)]);
      expect(m.octets.every((o) => (o - 128).abs() <= 1), isTrue);
    });

    test('tailles différentes : refusé', () {
      expect(() => moyenneFlux([fluxGris(4, 2, 16), fluxGris(2, 2, 16)]),
          throwsArgumentError);
    });
  });

  group('rotationVers', () {
    // Photo en portrait : clair en haut à gauche, sombre ailleurs.
    final ImageRgb photo = motif(30, 40, (x, y) => x < 15 && y < 10 ? 250 : 20);

    for (final r in [90, 270]) {
      test('retrouve une rotation de $r°', () {
        // Image du viseur en paysage, tournée de −r par rapport à la photo.
        final ImageRgb flux = tourner(photo, 360 - r);
        expect(rotationVers(flux, photo), r);
      });
    }

    test('même orientation : 0 ou 180', () {
      expect(rotationVers(photo, photo), 0);
      expect(rotationVers(tourner(photo, 180), photo), 180);
    });
  });

  group('ajouterGrain', () {
    test('écart-type voulu, moyenne nulle', () {
      final ImageRgb image = motif(100, 100, (_, __) => 128);
      ajouterGrain(image, 0.05);
      double somme = 0, carres = 0;
      for (int i = 0; i < image.octets.length; i += 3) {
        final double d = image.octets[i] - 128.0;
        somme += d;
        carres += d * d;
      }
      final int n = image.octets.length ~/ 3;
      expect(somme / n, closeTo(0, 0.5));
      expect(sqrt(carres / n), closeTo(255 * 0.05, 0.5));
    });

    test('même graine : même grain', () {
      final a = motif(20, 20, (_, __) => 128),
          b = motif(20, 20, (_, __) => 128);
      ajouterGrain(a, 0.1);
      ajouterGrain(b, 0.1);
      expect(a.octets, b.octets);
    });

    test('grain de luminance : canaux égaux', () {
      final image = motif(10, 10, (_, __) => 128);
      ajouterGrain(image, 0.1);
      for (int i = 0; i < image.octets.length; i += 3) {
        expect(image.octets[i + 1], image.octets[i]);
        expect(image.octets[i + 2], image.octets[i]);
      }
    });

    test('nul : image inchangée', () {
      final image = motif(10, 10, (x, _) => x * 20);
      final avant = Uint8List.fromList(image.octets);
      ajouterGrain(image, 0);
      expect(image.octets, avant);
    });
  });

  test('reduire : plus grand côté borné, proportions gardées', () {
    final r = reduire(motif(400, 300, (_, __) => 100), 200);
    expect((r.largeur, r.hauteur), (200, 150));
    expect(reduire(motif(40, 30, (_, __) => 100), 200).largeur, 40);
  });

  group('flou de l\'arrière-plan', () {
    MasqueSujet masque(int l, int h, double Function(int x, int y) f) =>
        MasqueSujet(
            l,
            h,
            Float32List.fromList([
              for (int y = 0; y < h; y++)
                for (int x = 0; x < l; x++) f(x, y),
            ]));

    test('flouter : image uniforme inchangée', () {
      final image = motif(40, 30, (_, __) => 90);
      expect(flouter(image, 10).octets.every((o) => o == 90), isTrue);
    });

    test('flouter : un bord net devient progressif', () {
      final image = motif(60, 10, (x, _) => x < 30 ? 0 : 255);
      final f = flouter(image, 12);
      expect(pixel(f, 0, 5), 0);
      expect(pixel(f, 59, 5), 255);
      expect(pixel(f, 29, 5), inInclusiveRange(60, 195));
      for (int x = 1; x < 60; x++) {
        expect(pixel(f, x, 5), greaterThanOrEqualTo(pixel(f, x - 1, 5)));
      }
    });

    test('flouter : rayon nul, même image', () {
      final image = motif(10, 10, (x, _) => x);
      expect(identical(flouter(image, 0.5), image), isTrue);
    });

    test('masque : part du sujet et interpolation', () {
      final m = masque(4, 2, (x, _) => x < 1 ? 1 : 0);
      expect(m.partSujet, 0.25);
      expect(m.a(0, 0.5), 1);
      expect(m.a(1, 0.5), 0);
      expect(m.a(0.25, 0.5), closeTo(0.5, 1e-6));
    });

    test('masque adouci : uniforme inchangé, bord progressif', () {
      final uni = masque(10, 10, (_, __) => 1).adouci(2);
      expect(uni.valeurs.every((v) => (v - 1).abs() < 1e-6), isTrue);
      final bord = masque(20, 1, (x, _) => x < 10 ? 1 : 0).adouci(3);
      expect(bord.valeurs[9], inExclusiveRange(0, 1));
      expect(bord.valeurs[0], closeTo(1, 1e-6));
    });

    test('composer : sujet net, arrière-plan flou', () {
      final nette = motif(4, 4, (_, __) => 200);
      final floue = motif(4, 4, (_, __) => 50);
      final m = masque(2, 2, (x, _) => x == 0 ? 1 : 0);
      final c = composer(nette, floue, m);
      expect(pixel(c, 0, 0), 200);
      expect(pixel(c, 3, 3), 50);
    });

    test('flouterArrierePlan : rayon nul, image inchangée', () {
      final image = motif(20, 20, (x, _) => x * 10);
      final m = masque(5, 5, (_, __) => 0);
      expect(identical(flouterArrierePlan(image, m, 0), image), isTrue);
    });
  });
}
