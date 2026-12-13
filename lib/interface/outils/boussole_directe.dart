import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:spiphoto_app/spi_colors.dart';
import 'package:spiphoto_app/interface/outils/frise_soleil.dart';
import 'package:spiphoto_app/interface/outils/textes_soleil.dart';
import 'package:spiphoto_app/service/outils/boussole.dart';

/// Boussole en direct : cadran tourné selon le cap du téléphone, soleil
/// placé à l'azimut du lever ou du coucher, consigne pour lui faire face.
///
/// Le capteur n'écoute que si l'écran est visible (onglet affiché, aucune
/// page par-dessus : TickerMode) et l'appli au premier plan. Sans
/// magnétomètre, la carte disparaît (le cap reste affiché dans les lignes
/// Lever et Coucher).
class BoussoleDirecte extends StatefulWidget {
  final double? azimutLever;
  final double? azimutCoucher;

  /// Coucher choisi au départ (l'après-midi), sinon lever.
  final bool coucherAuDepart;

  const BoussoleDirecte({
    super.key,
    required this.azimutLever,
    required this.azimutCoucher,
    required this.coucherAuDepart,
  });

  @override
  State<BoussoleDirecte> createState() => _BoussoleDirecteState();
}

class _BoussoleDirecteState extends State<BoussoleDirecte> {
  late bool _coucher = widget.coucherAuDepart;
  LectureBoussole? _lecture;
  StreamSubscription<LectureBoussole>? _abonnement;
  late final AppLifecycleListener _cycle;
  bool _visible = false;
  bool _premierPlan = true;

  @override
  void initState() {
    super.initState();
    _cycle = AppLifecycleListener(
      onShow: () => _changer(premierPlan: true),
      onHide: () => _changer(premierPlan: false),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _changer(visible: TickerMode.valuesOf(context).enabled);
  }

  @override
  void didUpdateWidget(BoussoleDirecte ancien) {
    super.didUpdateWidget(ancien);
    if (ancien.coucherAuDepart != widget.coucherAuDepart) {
      _coucher = widget.coucherAuDepart;
    }
  }

  void _changer({bool? visible, bool? premierPlan}) {
    _visible = visible ?? _visible;
    _premierPlan = premierPlan ?? _premierPlan;
    final bool ecouter = _visible && _premierPlan;
    if (ecouter && _abonnement == null) {
      _abonnement = Boussole.lectures().listen((l) {
        if (mounted) setState(() => _lecture = l);
      });
    } else if (!ecouter && _abonnement != null) {
      _abonnement!.cancel();
      _abonnement = null;
    }
  }

  @override
  void dispose() {
    _abonnement?.cancel();
    _cycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final LectureBoussole? lecture = _lecture;
    final double? lever = widget.azimutLever;
    final double? coucher = widget.azimutCoucher;
    if ((lecture != null && !lecture.disponible) ||
        (lever == null && coucher == null)) {
      return const SizedBox.shrink();
    }
    final bool surCoucher = coucher != null && (_coucher || lever == null);
    final double cible = surCoucher ? coucher : lever!;
    final double? cap = lecture?.cap;

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 5, 16, 5),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
        child: Column(
          children: [
            Row(
              children: [
                Text(
                  'BOUSSOLE',
                  style: TextStyle(
                    color: context.spi.encreSecondaire,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 2,
                  ),
                ),
                const SizedBox(width: 6),
                Tooltip(
                  message: aideBoussole,
                  triggerMode: TooltipTriggerMode.tap,
                  showDuration: const Duration(seconds: 8),
                  child: Icon(Icons.info_outline,
                      size: 16, color: context.spi.accent),
                ),
                const Spacer(),
                SegmentedButton<bool>(
                  segments: [
                    ButtonSegment<bool>(
                        value: false,
                        label: const Text('Lever'),
                        enabled: lever != null),
                    ButtonSegment<bool>(
                        value: true,
                        label: const Text('Coucher'),
                        enabled: coucher != null),
                  ],
                  selected: {surCoucher},
                  showSelectedIcon: false,
                  style: const ButtonStyle(
                    visualDensity: VisualDensity.compact,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onSelectionChanged: (s) => setState(() => _coucher = s.first),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Semantics(
              label: cap == null
                  ? 'Boussole en attente du capteur'
                  : guideBoussole(angleRelatif(cible, cap), lever: !surCoucher),
              child: SizedBox(
                width: 200,
                height: 200,
                child: CustomPaint(
                  painter: _PeintreCadran(
                    cap: cap,
                    cible: cible,
                    encre: context.spi.encre,
                    encreTertiaire: context.spi.encreTertiaire,
                    fond: context.spi.surfaceAlt,
                    repere: context.spi.mauve,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              cap == null
                  ? 'Lecture de la boussole…'
                  : guideBoussole(angleRelatif(cible, cap), lever: !surCoucher),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (cap != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  '${libelleCapTelephone(cap)} · '
                  '${surCoucher ? 'coucher' : 'lever'} à ${libelleCap(cible)}',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: context.spi.encreSecondaire, fontSize: 12),
                ),
              ),
            if (lecture?.aEtalonner ?? false)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Row(
                  children: [
                    Icon(Icons.screen_rotation_alt,
                        size: 18, color: context.spi.accent),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(messageEtalonnage,
                          style: TextStyle(
                              color: context.spi.encreSecondaire,
                              fontSize: 13)),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Cadran : rose des vents tournée de −cap (le haut = où pointe le
/// téléphone), soleil à l'azimut [cible], repère fixe en haut.
class _PeintreCadran extends CustomPainter {
  final double? cap;
  final double cible;
  final Color encre;
  final Color encreTertiaire;
  final Color fond;
  final Color repere;

  _PeintreCadran({
    required this.cap,
    required this.cible,
    required this.encre,
    required this.encreTertiaire,
    required this.fond,
    required this.repere,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final Offset c = size.center(Offset.zero);
    final double r = size.shortestSide / 2 - 14;
    canvas.drawCircle(c, r, Paint()..color = fond);
    canvas.drawCircle(
        c,
        r,
        Paint()
          ..color = encreTertiaire
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1);

    final double rotation = -(cap ?? 0) * pi / 180;
    Offset point(double azimut, double rayon) {
      final double a = azimut * pi / 180 + rotation;
      return c + Offset(sin(a), -cos(a)) * rayon;
    }

    // Graduations tous les 15°, plus longues tous les 90°.
    for (int d = 0; d < 360; d += 15) {
      final bool cardinal = d % 90 == 0;
      canvas.drawLine(
          point(d.toDouble(), r),
          point(d.toDouble(), r - (cardinal ? 10 : 5)),
          Paint()
            ..color = cardinal ? encre : encreTertiaire
            ..strokeWidth = cardinal ? 2 : 1);
    }

    // Points cardinaux.
    const Map<int, String> lettres = {0: 'N', 90: 'E', 180: 'S', 270: 'O'};
    lettres.forEach((d, lettre) {
      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: lettre,
          style: TextStyle(
            color: d == 0 ? repere : encre,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final Offset p = point(d.toDouble(), r - 22);
      tp.paint(canvas, p - Offset(tp.width / 2, tp.height / 2));
    });

    // Direction du soleil : trait du centre et soleil sur le bord.
    if (cap != null) {
      canvas.drawLine(
          c,
          point(cible, r),
          Paint()
            ..color = CouleursLumiere.doree
            ..strokeWidth = 3
            ..strokeCap = StrokeCap.round);
      final Offset soleil = point(cible, r + 2);
      canvas.drawCircle(soleil, 10, Paint()..color = CouleursLumiere.doree);
      canvas.drawCircle(
          soleil,
          10,
          Paint()
            ..color = Colors.black.withValues(alpha: 0.35)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1);
    }
    canvas.drawCircle(c, 4, Paint()..color = encre);

    // Repère fixe : là où pointe le téléphone.
    final Path triangle = Path()
      ..moveTo(c.dx, c.dy - r - 12)
      ..lineTo(c.dx - 8, c.dy - r - 1)
      ..lineTo(c.dx + 8, c.dy - r - 1)
      ..close();
    canvas.drawPath(triangle, Paint()..color = repere);
  }

  @override
  bool shouldRepaint(_PeintreCadran ancien) =>
      ancien.cap != cap ||
      ancien.cible != cible ||
      ancien.encre != encre ||
      ancien.fond != fond;
}
