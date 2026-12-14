// Textes de l'outil « Du capteur à l'image », en français (fonctions pures,
// sans import Flutter, testées). Espace fine insécable pour les milliers
// (« 16 384 »), espace insécable avant « % » et les deux-points.
import 'package:spiphoto_app/interface/outils/textes_exposition.dart'
    show quantiteIL;
import 'package:spiphoto_app/service/outils/raw.dart';

/// Étapes du parcours, dans l'ordre.
enum EtapeRaw {
  photosites,
  bayer,
  dematricage,
  balance,
  courbe,
  rawJpeg,
}

String titreEtape(EtapeRaw e) => switch (e) {
      EtapeRaw.photosites => 'Les photosites',
      EtapeRaw.bayer => 'La matrice de Bayer',
      EtapeRaw.dematricage => 'Le dématriçage',
      EtapeRaw.balance => 'La balance des blancs',
      EtapeRaw.courbe => 'La courbe tonale',
      EtapeRaw.rawJpeg => 'RAW contre JPEG',
    };

String explicationEtape(EtapeRaw e) => switch (e) {
      EtapeRaw.photosites => 'Le capteur est une grille de photosites. '
          'Chacun compte la lumière qu\'il reçoit pendant la pose, sans en '
          'voir la couleur. Quand il est plein, il sature\u00A0: toute '
          'lumière en plus est perdue, c\'est une haute lumière brûlée.',
      EtapeRaw.bayer => 'Pour voir les couleurs, chaque photosite est '
          'coiffé d\'un filtre rouge, vert ou bleu, en damier\u00A0: la '
          'matrice de Bayer. Chaque photosite ne mesure donc qu\'une seule '
          'couleur. Le vert compte double, comme pour l\'œil, plus sensible '
          'au vert.',
      EtapeRaw.dematricage => 'Pour obtenir une couleur complète à chaque '
          'pixel, l\'appareil devine les deux couleurs qui manquent à partir '
          'des photosites voisins\u00A0: c\'est le dématriçage. Sur les '
          'détails fins, la devinette se trompe\u00A0: des fausses couleurs '
          'et du moiré apparaissent. Les appareils emploient des méthodes '
          'plus fines, et souvent un filtre qui adoucit l\'image avant le '
          'capteur.',
      EtapeRaw.balance => 'Les données brutes sont verdâtres\u00A0: les '
          'photosites verts captent plus de lumière que les rouges et les '
          'bleus. L\'appareil multiplie le rouge et le bleu pour que les '
          'blancs redeviennent blancs, selon la lumière de la scène\u00A0: '
          'c\'est la balance des blancs. Dans un RAW, elle n\'est qu\'une '
          'indication\u00A0: on la change après coup sans rien perdre.',
      EtapeRaw.courbe => 'Les photosites comptent la lumière de façon '
          'linéaire\u00A0: deux fois plus de lumière, deux fois plus de '
          'signal. L\'œil, lui, distingue bien mieux les nuances dans les '
          'ombres. Affichées telles quelles, les valeurs donnent une image '
          'sombre et terne\u00A0; l\'appareil applique une courbe (gamma) '
          'qui éclaircit les ombres et les tons moyens.',
      EtapeRaw.rawJpeg => 'Le boîtier place le blanc d\'un JPEG environ '
          '1\u00A0IL sous la saturation des photosites\u00A0: ce qui dépasse '
          'est écrêté à l\'enregistrement, et perdu. Le RAW garde tout '
          'jusqu\'à la saturation, sur 16\u202F384 niveaux. Sur une photo '
          'trop claire, on assombrit le RAW au développement et les hautes '
          'lumières reviennent\u00A0; le JPEG ne rend qu\'un aplat. Dans les '
          'ombres, l\'écart est bien plus faible.',
    };

/// « 16 384 », « 256 ».
String _milliers(int n) {
  if (n < 1000) return '$n';
  final String s = '$n';
  return '${s.substring(0, s.length - 3)}\u202F${s.substring(s.length - 3)}';
}

/// « 14 bits : 16 384 niveaux ».
String libelleNiveaux(int bits) =>
    '$bits\u00A0bits\u00A0: ${_milliers(niveaux(bits))} niveaux';

/// Part des photosites saturés : « Aucun photosite saturé », « Moins de
/// 1 % des photosites saturés », « 12 % des photosites saturés ».
String libelleSaturation(double part) {
  if (part <= 0) return 'Aucun photosite saturé';
  final int p = (part * 100).round();
  if (p < 1) return 'Moins de 1\u00A0% des photosites saturés';
  return '$p\u00A0% des photosites saturés';
}

const String legendeNiveaux = 'Les ombres (le 1/64 le plus sombre de la '
    'plage) éclaircies pour l\'écran\u00A0: avec peu de niveaux, le '
    'dégradé se casse en marches.';

const String repartitionBayer =
    '50\u00A0% vert · 25\u00A0% rouge · 25\u00A0% bleu';

const String aideZoom = 'Pincez la photo pour voir les pixels.';

/// Méthodes de la page Dématriçage.
enum MethodeDematricage { mosaique, voisin, bilineaire }

String nomMethode(MethodeDematricage m) => switch (m) {
      MethodeDematricage.mosaique => 'Mosaïque',
      MethodeDematricage.voisin => 'Plus proche voisin',
      MethodeDematricage.bilineaire => 'Bilinéaire',
    };

String legendeMethode(MethodeDematricage m) => switch (m) {
      MethodeDematricage.mosaique =>
        'Les valeurs du capteur\u00A0: une seule couleur par pixel.',
      MethodeDematricage.voisin => 'Chaque bloc de 4 photosites donne une '
          'seule couleur\u00A0: l\'image perd la moitié de sa définition.',
      MethodeDematricage.bilineaire => 'Chaque couleur manquante est la '
          'moyenne des voisins\u00A0: l\'image est plus douce, mais des '
          'couleurs qui n\'existent pas bordent les détails fins.',
    };

const String aideAvantApres = 'Appui long sur la photo\u00A0: la scène '
    'd\'origine.';

/// Force de la courbe tonale (0 à 1) : « Aucune (linéaire) », « 50 % »,
/// « Complète (sRGB) ».
String libelleCourbe(double force) {
  final int p = (force * 100).round();
  if (p <= 0) return 'Aucune (linéaire)';
  if (p >= 100) return 'Complète (sRGB)';
  return '$p\u00A0%';
}

/// « Gris moyen (18 %) affiché à 118 sur 255 ».
String libelleGrisMoyen(double force) => 'Gris moyen (18\u00A0%) affiché à '
    '${(courbeTonale(0.18, force) * 255).round()} sur 255';

const String lienBalance = 'Ouvrir l\'outil Balance des blancs';

/// Fichier enregistré, page RAW contre JPEG.
enum FormatFichier { raw, jpeg }

String nomFormat(FormatFichier f) => switch (f) {
      FormatFichier.raw => 'RAW (14\u00A0bits)',
      FormatFichier.jpeg => 'JPEG (8\u00A0bits)',
    };

/// Cas de la page RAW contre JPEG.
enum CasRawJpeg { hautesLumieres, ombres }

String nomCas(CasRawJpeg c) => switch (c) {
      CasRawJpeg.hautesLumieres => 'Trop claire',
      CasRawJpeg.ombres => 'Trop sombre',
    };

/// Ce que montre chaque cas.
String legendeCas(CasRawJpeg c) => switch (c) {
      CasRawJpeg.hautesLumieres => 'Assombrie au développement\u00A0: le RAW '
          'retrouve les blancs et leurs détails, le JPEG reste écrêté.',
      CasRawJpeg.ombres => 'Éclaircie au développement\u00A0: RAW et JPEG '
          'remontent tous deux, avec du bruit\u00A0; la courbe du JPEG garde '
          'assez de niveaux dans les ombres.',
    };

/// « Prise surexposée de 1 IL 1/3 », « Prise sous-exposée de 2 IL ».
String detailPrise(int tiers) => switch (tiers.sign) {
      1 => 'Prise surexposée de ${quantiteIL(tiers)}',
      -1 => 'Prise sous-exposée de ${quantiteIL(tiers)}',
      _ => 'Prise bien exposée',
    };

/// « 40 % des pixels écrêtés dans le JPEG ».
String libelleEcretes(double part, FormatFichier f) {
  final String fichier = f == FormatFichier.raw ? 'le RAW' : 'le JPEG';
  final int p = (part * 100).round();
  if (part <= 0) return 'Aucun pixel écrêté dans $fichier';
  if (p < 1) return 'Moins de 1\u00A0% des pixels écrêtés dans $fichier';
  return '$p\u00A0% des pixels écrêtés dans $fichier';
}
