import 'package:flutter/material.dart';
import 'package:spiphoto_app/spi_colors.dart';
import 'package:spiphoto_app/interface/outils/textes_exposition.dart';
import 'package:spiphoto_app/interface/outils/vignette_exposition.dart';
import 'package:spiphoto_app/service/outils/exposition.dart';
import 'package:spiphoto_app/service/outils/preferences_calculateur.dart';

enum _Mode { equivalence, libre }

/// Calculateur d'exposition : triangle ouverture · vitesse · ISO.
///
/// Équivalence : un réglage est verrouillé ; modifier un autre réglage
/// ajuste le troisième pour garder la même exposition.
/// Libre : rien n'est compensé ; une jauge montre l'écart avec la référence.
class CalculateurExpositionScreen extends StatefulWidget {
  const CalculateurExpositionScreen({super.key});

  @override
  State<CalculateurExpositionScreen> createState() =>
      _CalculateurExpositionScreenState();
}

class _CalculateurExpositionScreenState
    extends State<CalculateurExpositionScreen> {
  final PreferencesCalculateur _prefs = PreferencesCalculateur.instance;

  _Mode _mode = _Mode.equivalence;
  Exposition _expo = Exposition.depart;
  Exposition _reference = Exposition.depart;
  Reglage _verrou = Reglage.iso;

  // Dernier geste (bouton ou glissement du curseur) : état de départ et
  // réglage modifié, pour l'explication du mode Équivalence.
  Exposition? _avantGeste;
  Reglage? _modifie;
  bool _butee = false;

  Pas get _pas => _prefs.pas.value;

  @override
  void initState() {
    super.initState();
    _prefs.charger().then((_) {
      if (mounted) setState(() {});
    });
  }

  void _debutGeste(Reglage r) {
    _avantGeste = _expo;
    _modifie = r;
  }

  void _modifier(Reglage r, int index) {
    if (index == _expo.index(r)) return;
    if (_mode == _Mode.libre) {
      setState(() => _expo = _expo.avec(r, index));
      return;
    }
    final Exposition? compensee = compenser(_expo, r, index, _verrou);
    setState(() {
      _butee = compensee == null;
      if (compensee != null) _expo = compensee;
    });
  }

  void _changerMode(_Mode mode) {
    setState(() {
      _mode = mode;
      _avantGeste = null;
      _modifie = null;
      _butee = false;
      // La référence du mode Libre part des réglages en cours.
      if (mode == _Mode.libre) _reference = _expo;
    });
  }

  void _verrouiller(Reglage r) {
    setState(() {
      _verrou = r;
      _avantGeste = null;
      _modifie = null;
      _butee = false;
    });
  }

  void _changerPas(bool tiers) {
    _prefs.choisirPas(tiers ? Pas.tiersIL : Pas.unIL);
    setState(() {
      if (!tiers) {
        _expo = _expo.arrondiAuILEntier();
        _reference = _reference.arrondiAuILEntier();
      }
      _avantGeste = null;
      _butee = false;
    });
  }

  void _reinitialiser() {
    setState(() {
      _expo = Exposition.depart;
      _reference = Exposition.depart;
      _avantGeste = null;
      _modifie = null;
      _butee = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.spi.fond,
      appBar: AppBar(
        backgroundColor: context.spi.surface,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          color: context.spi.encre,
          tooltip: 'Retour',
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          'Calculateur d\'exposition',
          style: TextStyle(
            color: context.spi.encre,
            fontSize: 15.0,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.0,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.restart_alt),
            color: context.spi.encre,
            tooltip: 'Revenir à f/8, 1/125, ISO 100',
            onPressed: _reinitialiser,
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(
            height: 1,
            color: SpiColors.olive.withValues(alpha: 0.4),
          ),
        ),
      ),
      body: _Disposition(
        apercu: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SegmentedButton<_Mode>(
              segments: const [
                ButtonSegment(
                  value: _Mode.equivalence,
                  label: Text('Équivalence'),
                  icon: Icon(Icons.balance_outlined),
                ),
                ButtonSegment(
                  value: _Mode.libre,
                  label: Text('Libre'),
                  icon: Icon(Icons.tune_outlined),
                ),
              ],
              selected: {_mode},
              showSelectedIcon: false,
              onSelectionChanged: (choix) => _changerMode(choix.first),
            ),
          ),
          _ModeBoitier(
            mode: modeBoitier(
              libre: _mode == _Mode.libre,
              verrouille: _verrou,
              modifie: _modifie,
            ),
            aide: aideModeBoitier(libre: _mode == _Mode.libre),
          ),
          // Légende des boutons : le + de l'ouverture fait baisser le nombre
          // affiché (f/8 → f/5.6), à dire autrement que par une infobulle.
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: DefaultTextStyle.merge(
              style: TextStyle(
                color: context.spi.encreSecondaire,
                fontSize: 12,
              ),
              child: IconTheme.merge(
                data: IconThemeData(
                  color: context.spi.encreSecondaire,
                  size: 16,
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.remove),
                    Text(' moins de lumière   ·   '),
                    Icon(Icons.add),
                    Text(' plus de lumière'),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: VignetteExposition(
              expo: _expo,
              // En Équivalence, l'exposition ne change pas : luminosité fixe.
              ecart: _mode == _Mode.libre ? _expo.ecartEnTiers(_reference) : 0,
            ),
          ),
          // Le retour (explication ou jauge) reste en haut, toujours visible
          // pendant que l'on manipule les réglages.
          if (_mode == _Mode.equivalence)
            _Message(
              texte: _butee
                  ? 'Limite atteinte\u00A0: déverrouillez un autre réglage.'
                  : (_avantGeste != null && _modifie != null
                          ? explicationEquivalence(
                              _avantGeste!, _expo, _modifie!)
                          : null) ??
                      'Verrouillez un réglage, puis modifiez-en un autre\u00A0: '
                          'le troisième compense, l\'exposition reste la '
                          'même.',
              alerte: _butee,
            )
          else
            _PanneauLibre(
              ecart: _expo.ecartEnTiers(_reference),
              reference: _reference,
              onDefinirReference: () => setState(() => _reference = _expo),
            ),
        ],
        reglages: [
          for (final Reglage r in Reglage.values)
            _LigneReglage(
              reglage: r,
              index: _expo.index(r),
              crans: _pas.crans,
              verrouille: _mode == _Mode.equivalence ? _verrou == r : null,
              onVerrouiller: () => _verrouiller(r),
              onDebut: () => _debutGeste(r),
              onChanged: (i) => _modifier(r, i),
            ),
          SwitchListTile(
            title: const Text('Pas de 1/3\u00A0d\'IL'),
            subtitle: Text(
              _pas == Pas.tiersIL
                  ? 'Réglages au tiers, comme sur la plupart des boîtiers'
                  : 'Réglages par IL entier (un «\u00A0diaph\u00A0»)',
              style: TextStyle(color: context.spi.encreSecondaire),
            ),
            value: _pas == Pas.tiersIL,
            activeTrackColor: SpiColors.olive,
            onChanged: _changerPas,
          ),
        ],
      ),
    );
  }
}

/// Aperçu (bascule, vignette, explication ou jauge) au-dessus des réglages ;
/// en paysage sur un écran assez large, côte à côte, pour voir l'effet d'un
/// réglage pendant qu'on le manipule.
class _Disposition extends StatelessWidget {
  final List<Widget> apercu;
  final List<Widget> reglages;

  const _Disposition({required this.apercu, required this.reglages});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, contraintes) {
      final bool colonnes = contraintes.maxWidth >= 600 &&
          contraintes.maxWidth > contraintes.maxHeight;
      if (!colonnes) {
        return ListView(
          padding: const EdgeInsets.only(top: 16, bottom: 24),
          children: [...apercu, ...reglages],
        );
      }
      return SafeArea(
        top: false,
        bottom: false,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(top: 12, bottom: 16),
                children: apercu,
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(top: 8, bottom: 16),
                children: reglages,
              ),
            ),
          ],
        ),
      );
    });
  }
}

/// Un réglage : − / nom et valeur / + / cadenas (mode Équivalence), puis
/// le curseur.
///
/// Curseur et boutons sont orientés selon la lumière : vers la droite (+),
/// toujours plus de lumière. L'ouverture est donc inversée (f/22 à gauche,
/// f/1.4 à droite) : une compensation fait partir deux curseurs en sens
/// opposé, et le mode Libre se lit dans le même sens que la jauge.
class _LigneReglage extends StatelessWidget {
  final Reglage reglage;
  final int index;
  final int crans;

  /// Null : pas de cadenas (mode Libre).
  final bool? verrouille;
  final VoidCallback onVerrouiller;
  final VoidCallback onDebut;
  final ValueChanged<int> onChanged;

  const _LigneReglage({
    required this.reglage,
    required this.index,
    required this.crans,
    required this.verrouille,
    required this.onVerrouiller,
    required this.onDebut,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final bool actif = verrouille != true;
    final int dernier = reglage.nombreDeCrans - 1;
    final String nom = nomReglage(reglage);

    // Position sur le curseur (0 = le moins de lumière) <-> index.
    int versIndex(int position) =>
        reglage.sens > 0 ? position : dernier - position;
    final int position = versIndex(index);

    void pas(int sens) {
      onDebut();
      onChanged(versIndex(position + sens * crans));
    }

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 5, horizontal: 16),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.remove),
                  tooltip: 'Moins de lumière\u00A0: $nom',
                  onPressed:
                      actif && position - crans >= 0 ? () => pas(-1) : null,
                ),
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        nom.toUpperCase(),
                        style: TextStyle(
                          color: context.spi.encreSecondaire,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 2.0,
                        ),
                      ),
                      Text(
                        libelleReglage(reglage, index),
                        style: TextStyle(
                          color: actif
                              ? context.spi.encre
                              : context.spi.encreTertiaire,
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                          height: 1.2,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.add),
                  tooltip: 'Plus de lumière\u00A0: $nom',
                  onPressed: actif && position + crans <= dernier
                      ? () => pas(1)
                      : null,
                ),
                if (verrouille != null)
                  IconButton(
                    icon: Icon(verrouille! ? Icons.lock : Icons.lock_open),
                    color: verrouille!
                        ? context.spi.mauve
                        : context.spi.encreTertiaire,
                    tooltip: verrouille!
                        ? '$nom verrouillé'
                        : 'Verrouiller\u00A0: $nom',
                    onPressed: onVerrouiller,
                  ),
              ],
            ),
            Slider(
              value: position.toDouble(),
              max: dernier.toDouble(),
              divisions: dernier ~/ crans,
              activeColor: SpiColors.olive,
              inactiveColor: context.spi.surfaceElevee,
              label: libelleReglage(reglage, index),
              onChangeStart: actif ? (_) => onDebut() : null,
              onChanged: actif ? (v) => onChanged(versIndex(v.round())) : null,
            ),
          ],
        ),
      ),
    );
  }
}

/// Mode du reflex équivalent, discret, avec une aide à l'appui sur ⓘ.
class _ModeBoitier extends StatelessWidget {
  final ModeBoitier? mode;
  final String aide;

  const _ModeBoitier({required this.mode, required this.aide});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Tooltip(
        message: aide,
        // Un appui simple suffit : l'appui long passe inaperçu.
        triggerMode: TooltipTriggerMode.tap,
        showDuration: const Duration(seconds: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: Text(
                libelleModeBoitier(mode),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: context.spi.accent,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.info_outline, size: 14, color: context.spi.accent),
          ],
        ),
      ),
    );
  }
}

/// Explication du mode Équivalence, ou alerte de butée.
class _Message extends StatelessWidget {
  final String texte;
  final bool alerte;

  const _Message({required this.texte, required this.alerte});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.spi.surfaceAlt,
        borderRadius: BorderRadius.circular(10),
        border: alerte ? Border.all(color: SpiColors.erreur) : null,
      ),
      child: Row(
        children: [
          Icon(
            alerte ? Icons.block : Icons.info_outline,
            size: 20,
            color: alerte ? SpiColors.erreur : context.spi.mauve,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              texte,
              style: TextStyle(
                color: context.spi.encre,
                fontSize: 13,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Mode Libre : jauge de l'écart avec la référence et bouton pour la
/// redéfinir.
class _PanneauLibre extends StatelessWidget {
  final int ecart;
  final Exposition reference;
  final VoidCallback onDefinirReference;

  const _PanneauLibre({
    required this.ecart,
    required this.reference,
    required this.onDefinirReference,
  });

  @override
  Widget build(BuildContext context) {
    final String referenceTexte = Reglage.values
        .map((r) => libelleReglage(r, reference.index(r)))
        .join(' · ');

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 5),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
        child: Column(
          children: [
            Text(
              libelleEcart(ecart),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Semantics(
              label: 'Jauge d\'exposition\u00A0: ${libelleEcart(ecart)}',
              child: SizedBox(
                height: 42,
                width: double.infinity,
                child: CustomPaint(
                  painter: _JaugePainter(
                    ecart: ecart,
                    trait: context.spi.encreTertiaire,
                    texte: context.spi.encreSecondaire,
                    curseur: ecart == 0 ? SpiColors.olive : context.spi.mauve,
                  ),
                ),
              ),
            ),
            Text(
              'Référence\u00A0: $referenceTexte',
              style:
                  TextStyle(color: context.spi.encreSecondaire, fontSize: 12),
            ),
            TextButton.icon(
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: onDefinirReference,
              icon: Icon(Icons.push_pin_outlined, color: context.spi.mauve),
              label: Text(
                'Définir comme référence',
                style: TextStyle(color: context.spi.mauve),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Jauge de −3 à +3 IL graduée en tiers ; au-delà, le curseur reste en
/// butée (le libellé donne la valeur exacte).
class _JaugePainter extends CustomPainter {
  static const int _bornes = 9; // ±3 IL en tiers

  final int ecart;
  final Color trait;
  final Color texte;
  final Color curseur;

  _JaugePainter({
    required this.ecart,
    required this.trait,
    required this.texte,
    required this.curseur,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const double marge = 20;
    final double largeur = size.width - 2 * marge;
    const double yTrait = 16;
    double x(int t) => marge + (t + _bornes) / (2 * _bornes) * largeur;

    final Paint p = Paint()
      ..color = trait
      ..strokeWidth = 1.5;
    canvas.drawLine(Offset(x(-_bornes), yTrait), Offset(x(_bornes), yTrait), p);

    for (int t = -_bornes; t <= _bornes; t++) {
      final bool entier = t % 3 == 0;
      final double h = entier ? 7 : 3.5;
      canvas.drawLine(Offset(x(t), yTrait - h), Offset(x(t), yTrait + h), p);
      if (entier) {
        final int il = t ~/ 3;
        final TextPainter tp = TextPainter(
          text: TextSpan(
            text: il > 0 ? '+$il' : (il < 0 ? '−${-il}' : '0'),
            style: TextStyle(color: texte, fontSize: 11),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(x(t) - tp.width / 2, yTrait + 10));
      }
    }

    final int borne = ecart.clamp(-_bornes, _bornes);
    canvas.drawCircle(Offset(x(borne), yTrait), 7, Paint()..color = curseur);
    if (ecart.abs() > _bornes) {
      // Petite flèche vers l'extérieur : valeur hors jauge.
      final double s = ecart.sign.toDouble();
      final Path fleche = Path()
        ..moveTo(x(borne) + s * 10, yTrait - 5)
        ..lineTo(x(borne) + s * 15, yTrait)
        ..lineTo(x(borne) + s * 10, yTrait + 5)
        ..close();
      canvas.drawPath(fleche, Paint()..color = curseur);
    }
  }

  @override
  bool shouldRepaint(_JaugePainter old) =>
      old.ecart != ecart ||
      old.trait != trait ||
      old.texte != texte ||
      old.curseur != curseur;
}
