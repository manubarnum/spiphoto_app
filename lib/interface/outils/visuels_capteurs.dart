import 'dart:math';

import 'package:flutter/material.dart';
import 'package:spiphoto_app/spi_colors.dart';
import 'package:spiphoto_app/interface/outils/textes_capteurs.dart';
import 'package:spiphoto_app/service/outils/capteurs.dart';

/// Schéma de l'angle de champ horizontal, vu de dessus et couché : le
/// capteur à gauche, l'objectif à la distance de la focale, le faisceau
/// vers la scène à droite. Capteur et focale sont à la même échelle, donc
/// l'angle est exact ; au-delà d'une certaine focale, l'axe est coupé.
class SchemaAngle extends StatelessWidget {
  final Capteur choisi;
  final double focale;

  const SchemaAngle({super.key, required this.choisi, required this.focale});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Schéma de l\'angle de champ : ${libelleCapteur(choisi)}, '
          '${legendeSchemaAngle(focale, choisi)}',
      child: Container(
        height: 150,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: context.spi.surface,
          borderRadius: BorderRadius.circular(10),
        ),
        child: CustomPaint(
          size: Size.infinite,
          painter: _AnglePainter(
            choisi: choisi,
            focale: focale,
            texte: context.spi.encreSecondaire,
            accent: context.spi.mauve,
          ),
        ),
      ),
    );
  }
}

class _AnglePainter extends CustomPainter {
  static const double _marge = 12;

  final Capteur choisi;
  final double focale;
  final Color texte;
  final Color accent;

  _AnglePainter({
    required this.choisi,
    required this.focale,
    required this.texte,
    required this.accent,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final double haut = _marge;
    final double bas = size.height - _marge - 16;
    final double yAxe = (haut + bas) / 2;
    final double xCapteur = _marge + 6;
    final double droite = size.width - _marge;

    // Une seule échelle pour le capteur et la focale : un 100 mm tient
    // entre le capteur et l'objectif. Au-delà, l'axe est coupé et
    // l'objectif reste au bout de sa zone.
    final double distanceMax = (droite - xCapteur) * 0.45;
    final double echelle = distanceMax / 100; // px par mm
    final double distance = focale * echelle;
    final bool coupe = distance > distanceMax;
    final double xObjectif = xCapteur + min(distance, distanceMax);
    final Offset objectif = Offset(xObjectif, yAxe);
    final double longueurScene = droite - xObjectif;
    final double demiCapteur = choisi.largeur / 2 * echelle;
    final double a = angleDeChamp(focale, choisi).horizontal / 2 * pi / 180;

    canvas.save();
    canvas.clipRect(Rect.fromLTRB(0, 0, size.width, bas + 4));

    // Faisceau vers la scène, rempli.
    final Offset sceneH = Offset(droite, yAxe - longueurScene * tan(a));
    final Offset sceneB = Offset(droite, yAxe + longueurScene * tan(a));
    canvas.drawPath(
      Path()
        ..moveTo(objectif.dx, objectif.dy)
        ..lineTo(sceneH.dx, sceneH.dy)
        ..lineTo(sceneB.dx, sceneB.dy)
        ..close(),
      Paint()..color = accent.withValues(alpha: 0.18),
    );
    final Paint rayon = Paint()
      ..strokeWidth = 1.5
      ..color = accent;
    canvas.drawLine(objectif, sceneH, rayon);
    canvas.drawLine(objectif, sceneB, rayon);

    // Côté capteur : des bords du capteur à l'objectif (les rayons se
    // croisent dans l'objectif). Axe coupé : un morceau à chaque bout.
    final Offset capteurH = Offset(xCapteur, yAxe - demiCapteur);
    final Offset capteurB = Offset(xCapteur, yAxe + demiCapteur);
    if (!coupe) {
      canvas.drawLine(capteurH, objectif, rayon);
      canvas.drawLine(capteurB, objectif, rayon);
    } else {
      final double l = (xObjectif - xCapteur) * 0.3;
      for (final int cote in [-1, 1]) {
        final Offset bord = cote < 0 ? capteurH : capteurB;
        // Depuis l'objectif vers le bord du capteur, au vrai angle.
        canvas.drawLine(
            objectif, objectif + Offset(-l, cote * l * tan(a)), rayon);
        // Depuis le bord du capteur vers l'objectif, au vrai angle.
        canvas.drawLine(bord, bord + Offset(l, -cote * l * tan(a)), rayon);
      }
      // Coupure : deux traits obliques en travers de l'axe.
      final double xCoupe = (xCapteur + xObjectif) / 2;
      final Paint traitCoupe = Paint()
        ..strokeWidth = 1.5
        ..color = texte;
      for (final double dx in [-3.0, 3.0]) {
        canvas.drawLine(Offset(xCoupe + dx - 3, yAxe + 9),
            Offset(xCoupe + dx + 3, yAxe - 9), traitCoupe);
      }
    }

    // Capteur et objectif.
    canvas.drawLine(
      capteurH,
      capteurB,
      Paint()
        ..strokeWidth = 4
        ..color = accent,
    );
    canvas.drawOval(
      Rect.fromCenter(center: objectif, width: 3, height: 10),
      Paint()..color = texte,
    );

    // Arc de l'angle (sa valeur est dans la légende).
    final double rayonArc = min(longueurScene * 0.35, (bas - haut) * 0.45);
    canvas.drawArc(
      Rect.fromCircle(center: objectif, radius: rayonArc),
      -a,
      2 * a,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = texte,
    );
    canvas.restore();

    final TextPainter legende = TextPainter(
      text: TextSpan(
        text: legendeSchemaAngle(focale, choisi),
        style: TextStyle(color: texte, fontSize: 11),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: size.width - 2 * _marge);
    legende.paint(
      canvas,
      Offset((size.width - legende.width) / 2,
          size.height - _marge - legende.height + 2),
    );
  }

  @override
  bool shouldRepaint(_AnglePainter old) =>
      old.choisi != choisi ||
      old.focale != focale ||
      old.texte != texte ||
      old.accent != accent;
}

/// La même photo vue par chaque capteur derrière le même objectif : la
/// photo entière est le champ du plein format à [focaleReference] ; chaque
/// cadre, celui d'un capteur (dimensions réelles) à la [focale] choisie.
/// Hors du cadre choisi, l'image est assombrie.
class CadragePhoto extends StatelessWidget {
  static const String image = 'assets/outils/cadrage.jpg';

  /// Focale plein format qui donne le champ de la photo entière.
  static const double focaleReference = 24;

  final Capteur choisi;
  final double focale;

  const CadragePhoto({super.key, required this.choisi, required this.focale});

  /// Le champ du capteur choisi dépasse la photo.
  static bool depasse(double focale, Capteur choisi) {
    final (double l, double h) =
        champRelatif(focale, choisi, focaleReference: focaleReference);
    return l > 1.0001 || h > 1.0001;
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Cadrage d\'un ${libelleFocaleMm(focale)} ${surCapteur(choisi)} '
          'sur une photo de paysage',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: AspectRatio(
          aspectRatio: 3 / 2,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(image, fit: BoxFit.cover),
              CustomPaint(
                painter: _CadresPainter(choisi: choisi, focale: focale),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CadresPainter extends CustomPainter {
  final Capteur choisi;
  final double focale;

  _CadresPainter({required this.choisi, required this.focale});

  @override
  void paint(Canvas canvas, Size size) {
    final Offset centre = size.center(Offset.zero);
    final Rect photo = Offset.zero & size;
    Rect rect(Capteur c) {
      final (double l, double h) = champRelatif(focale, c,
          focaleReference: CadragePhoto.focaleReference);
      return Rect.fromCenter(
        center: centre,
        width: size.width * l,
        height: size.height * h,
      );
    }

    final Rect r = rect(choisi);
    final Path dehors = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(photo)
      ..addRect(r);
    canvas.drawPath(dehors, Paint()..color = const Color(0x8C000000));

    final Paint contour = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0x99FFFFFF);
    for (final Capteur c in Capteur.values) {
      if (c != choisi) canvas.drawRect(rect(c), contour);
    }
    // Le cadre choisi reste visible même s'il déborde de la photo.
    final Rect visible = r.intersect(photo).deflate(1);
    canvas.drawRect(
      visible,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = SpiColors.texte,
    );

    // Nom du capteur au-dessus du cadre choisi (dedans s'il n'y a pas la
    // place), sur un fond sombre.
    final TextPainter nom = TextPainter(
      text: TextSpan(
        text: libelleCapteur(choisi),
        style: const TextStyle(
          color: SpiColors.texte,
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final double hauteur = nom.height + 4;
    final double haut = visible.top - hauteur - 2 >= 0
        ? visible.top - hauteur - 2
        : visible.top + 2;
    final double gauche =
        visible.left.clamp(0, max(0.0, size.width - nom.width - 8));
    final Rect fond = Rect.fromLTWH(gauche, haut, nom.width + 8, hauteur);
    canvas.drawRect(fond, Paint()..color = const Color(0x99000000));
    nom.paint(canvas, fond.topLeft + const Offset(4, 2));
  }

  @override
  bool shouldRepaint(_CadresPainter old) =>
      old.choisi != choisi || old.focale != focale;
}
