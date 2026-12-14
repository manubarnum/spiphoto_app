import 'dart:math';

import 'package:flutter/material.dart';
import 'package:spiphoto_app/spi_colors.dart';
import 'package:spiphoto_app/interface/outils/textes_capteurs.dart';
import 'package:spiphoto_app/service/outils/capteurs.dart';

/// Carte des deux schémas du capteur choisi, côte à côte : sa taille
/// (capteurs à l'échelle) et ce qu'il voit (angle de champ horizontal).
class SchemasCapteur extends StatelessWidget {
  final Capteur choisi;
  final double focale;

  const SchemasCapteur({super.key, required this.choisi, required this.focale});

  @override
  Widget build(BuildContext context) {
    final Color trait = context.spi.encreTertiaire;
    final Color texte = context.spi.encreSecondaire;
    final Color accent = context.spi.mauve;
    return Container(
      height: 150,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: context.spi.surface,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              label: 'Capteurs à l\'échelle : ${libelleCapteur(choisi)}, '
                  '${detailCapteur(choisi)}',
              child: CustomPaint(
                size: Size.infinite,
                painter: _EchellePainter(
                  choisi: choisi,
                  trait: trait,
                  texte: texte,
                  accent: accent,
                ),
              ),
            ),
          ),
          Expanded(
            child: Semantics(
              label: 'Schéma de l\'angle de champ : '
                  '${legendeAngle(focale, choisi)}',
              child: CustomPaint(
                size: Size.infinite,
                painter: _AnglePainter(
                  choisi: choisi,
                  focale: focale,
                  trait: trait,
                  texte: texte,
                  accent: accent,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

const double _marge = 12;

/// Légende centrée en bas d'un schéma.
void _legende(Canvas canvas, Size size, String texte, Color couleur) {
  final TextPainter t = TextPainter(
    text: TextSpan(text: texte, style: TextStyle(color: couleur, fontSize: 11)),
    textAlign: TextAlign.center,
    textDirection: TextDirection.ltr,
  )..layout(maxWidth: size.width - 2 * 6);
  t.paint(
    canvas,
    Offset((size.width - t.width) / 2, size.height - _marge - t.height + 2),
  );
}

/// Les capteurs à l'échelle, centrés sur l'axe de l'objectif : le capteur
/// choisi est rempli, les autres en contour.
class _EchellePainter extends CustomPainter {
  final Capteur choisi;
  final Color trait;
  final Color texte;
  final Color accent;

  _EchellePainter({
    required this.choisi,
    required this.trait,
    required this.texte,
    required this.accent,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Le plein format occupe la place disponible, légende comprise.
    final double echelle = min(
      (size.height - 2 * _marge - 16) / 24,
      (size.width - 2 * _marge) / 36,
    );
    final Offset centre =
        Offset(size.width / 2, _marge + (size.height - 2 * _marge - 16) / 2);

    Rect rect(Capteur c) => Rect.fromCenter(
          center: centre,
          width: c.largeur * echelle,
          height: c.hauteur * echelle,
        );

    // Du plus grand au plus petit, le choisi par-dessus.
    for (final Capteur c in Capteur.values) {
      if (c == choisi) continue;
      canvas.drawRect(
        rect(c),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = trait,
      );
    }
    final Rect r = rect(choisi);
    canvas.drawRect(r, Paint()..color = accent.withValues(alpha: 0.28));
    canvas.drawRect(
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = accent,
    );
    _legende(canvas, size, detailCapteur(choisi), texte);
  }

  @override
  bool shouldRepaint(_EchellePainter old) =>
      old.choisi != choisi ||
      old.trait != trait ||
      old.texte != texte ||
      old.accent != accent;
}

/// Angle de champ horizontal, vu de dessus : le capteur, l'objectif, et le
/// faisceau vers la scène à son vrai angle. Focale et capteur ne sont pas à
/// l'échelle : seul leur rapport, qui fait l'angle, est respecté. Pour un
/// autre capteur que le plein format, le faisceau du plein format à la même
/// focale est en pointillés.
class _AnglePainter extends CustomPainter {
  final Capteur choisi;
  final double focale;
  final Color trait;
  final Color texte;
  final Color accent;

  _AnglePainter({
    required this.choisi,
    required this.focale,
    required this.trait,
    required this.texte,
    required this.accent,
  });

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final double haut = _marge;
    final double bas = size.height - _marge - 16;
    // L'objectif aux trois quarts : la scène au-dessus, le capteur dessous.
    final double yObjectif = haut + (bas - haut) * 0.76;
    final Offset objectif = Offset(size.width / 2, yObjectif);
    final double hautScene = yObjectif - haut;
    final double hautCapteur = bas - yObjectif;

    double demiAngle(Capteur c) =>
        angleDeChamp(focale, c).horizontal / 2 * pi / 180;
    final double a = demiAngle(choisi);

    // Faisceau du plein format en pointillés.
    if (choisi != Capteur.pleinFormat) {
      final double aPf = demiAngle(Capteur.pleinFormat);
      final Paint pointilles = Paint()
        ..strokeWidth = 1
        ..color = trait;
      for (final int cote in [-1, 1]) {
        _pointilles(
          canvas,
          objectif,
          objectif + Offset(cote * hautScene * tan(aPf), -hautScene),
          pointilles,
        );
      }
    }

    // Faisceau du capteur choisi, rempli côté scène.
    final Offset gauche = objectif + Offset(-hautScene * tan(a), -hautScene);
    final Offset droite = objectif + Offset(hautScene * tan(a), -hautScene);
    canvas.drawPath(
      Path()
        ..moveTo(objectif.dx, objectif.dy)
        ..lineTo(gauche.dx, gauche.dy)
        ..lineTo(droite.dx, droite.dy)
        ..close(),
      Paint()..color = accent.withValues(alpha: 0.18),
    );
    final Paint rayon = Paint()
      ..strokeWidth = 1.5
      ..color = accent;
    // Côté capteur, les rayons se croisent dans l'objectif : même angle.
    final double demiCapteur = hautCapteur * tan(a);
    for (final int cote in [-1, 1]) {
      canvas.drawLine(
        objectif + Offset(-cote * demiCapteur, hautCapteur),
        objectif + Offset(cote * hautScene * tan(a), -hautScene),
        rayon,
      );
    }

    // Capteur et objectif.
    canvas.drawLine(
      objectif + Offset(-demiCapteur - 1, hautCapteur),
      objectif + Offset(demiCapteur + 1, hautCapteur),
      Paint()
        ..strokeWidth = 4
        ..color = accent,
    );
    canvas.drawOval(
      Rect.fromCenter(center: objectif, width: 12, height: 4),
      Paint()..color = texte,
    );

    // Arc de l'angle (sa valeur est dans la légende).
    final double rayonArc = hautScene * 0.45;
    canvas.drawArc(
      Rect.fromCircle(center: objectif, radius: rayonArc),
      -pi / 2 - a,
      2 * a,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = texte,
    );
    canvas.restore();

    _legende(canvas, size, legendeAngle(focale, choisi), texte);
  }

  void _pointilles(Canvas canvas, Offset de, Offset a, Paint p) {
    const double tiret = 4;
    const double espace = 4;
    final double longueur = (a - de).distance;
    final Offset dir = (a - de) / longueur;
    for (double d = 0; d < longueur; d += tiret + espace) {
      canvas.drawLine(de + dir * d, de + dir * min(d + tiret, longueur), p);
    }
  }

  @override
  bool shouldRepaint(_AnglePainter old) =>
      old.choisi != choisi ||
      old.focale != focale ||
      old.trait != trait ||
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
