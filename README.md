# 📸 SPIPHOTO App

Application mobile du club photo **SPIPHOTO**, développée avec Flutter. Elle permet aux membres du club de parcourir les albums publiés sur le site WordPress du club, de garder leurs photos préférées, de découvrir celles que le club préfère, et de poser une photo en fond d'écran.

---

## ✨ Fonctionnalités

- 🏠 **Accueil mosaïque** — l'album le plus récent en photo à la une, puis tous les albums par paires, chargés au fil du défilement
- 🖼️ **Albums** — grille de photos (2 colonnes en portrait, 4 en paysage), titre, auteur et nombre de photos
- 🗂️ **Sources de photos** — en plus des albums de spiphoto.fr (filtrables par catégorie), les galeries Piwigo et Lychee des adhérents, à activer depuis l'écran « Sources de photos » ; la liste vient du site du club. Pas de favoris sur ces galeries
- 🔍 **Visionneuse plein écran** — swipe entre les photos, zoom (pinch-to-zoom), barre d'actions fond d'écran / favori / partage
- 🖥️ **Fond d'écran avec aperçu** — choix de l'écran (accueil, verrouillage ou les deux), recadrage (zoom et déplacement) dans une maquette aux proportions du téléphone, puis pose
- ❤️ **Mes favoris** — les photos mises en favori, de la plus récente à la plus ancienne, synchronisées en temps réel
- 👥 **Le Club** — les photos préférées des membres, triables par nombre de favoris ou par date, avec les membres qui les ont choisies ; en tête, un bandeau annonce le prochain rendez-vous du club (un tap ouvre l'agenda, la croix le masque)
- 🎛️ **Outils** — calculateur d'exposition pédagogique (ouverture, vitesse, ISO) : en mode Équivalence, un réglage verrouillé et le troisième qui compense ; en mode Libre, une jauge de l'écart avec une référence ; une vignette illustre le flou d'arrière-plan, le mouvement et le grain, avec le mode du reflex correspondant. Profondeur de champ selon le format du capteur (plein format, APS-C, Micro 4/3, smartphone), la focale, l'ouverture et la distance de mise au point, avec un schéma de la zone nette et la mise au point à l'hyperfocale. Capteurs et focales : focale équivalente, angle de champ et flou équivalent selon la taille du capteur, schéma de l'angle de champ (capteur, focale, faisceau), cadre de chaque capteur sur une photo, et les objectifs du téléphone (focale réelle, capteur, équivalent). Balance des blancs : une photo vue sous une lumière (bougie, ampoule, néon, soleil, nuageux, ombre…) et corrigée par le réglage de l'appareil (préréglages, température, teinte), avec la dominante expliquée ; un défi en cinq manches pour retrouver une lumière cachée à l'œil ; une pipette pour neutraliser une zone grise et estimer la température de la lumière. Du capteur à l'image : un parcours en six pages sur un extrait agrandi aux pixels nets — photosites et saturation, matrice de Bayer, dématriçage (fausses couleurs), balance des blancs des données brutes, courbe tonale, et RAW contre JPEG (hautes lumières récupérables ou écrêtées). Heure dorée et heure bleue : pour un lieu (position du téléphone, commune recherchée ou lieu enregistré) et une date, frise de la journée, créneaux du matin et du soir, lever et coucher avec la direction du soleil, et une boussole en direct pour faire face au lever ou au coucher. Prise de vue : une photo, puis l'effet d'autres réglages simulé dessus (flou de l'arrière-plan, pose longue, exposition, grain), en avant / après, à enregistrer ou partager ; ouverte aussi depuis le calculateur et la profondeur de champ avec leurs réglages. Sans compte ; seuls la recherche d'une commune et le premier téléchargement du modèle de détourage utilisent le réseau
- 📅 **Agenda du Club** — les rendez-vous à venir du calendrier Google du club, regroupés par mois, avec description dépliable et lieu ouvert dans l'application de cartes ; les événements récurrents et sur plusieurs jours sont pris en charge
- 👤 **Compte** — connexion Google réservée aux comptes **@spiphoto.fr**, depuis l'icône en haut à droite ; suppression du compte, de son nom et de tous ses favoris depuis « Mon compte » (le compte Google n'est pas touché, voir la [politique de confidentialité](https://www.spiphoto.fr/politique-confidentialite-app/))
- 🌗 **Mode jour / nuit** — même palette et même comportement que le site : suit le réglage du téléphone, puis garde le choix de l'utilisateur
- 📤 **Partage** — partage d'une image avec légende via les apps installées
- ↩️ **Bouton retour** — referme l'écran ouvert, puis revient à l'onglet Albums, puis quitte l'application

---

## 🛠️ Technologies utilisées

| Technologie | Usage |
|---|---|
| [Flutter](https://flutter.dev) / [Dart](https://dart.dev) | Framework et langage |
| WordPress REST API | Source des albums et des photos |
| Google Agenda (flux iCal public) | Rendez-vous du club |
| Firebase Auth + `google_sign_in` | Connexion Google des membres (@spiphoto.fr) |
| Cloud Firestore | Favoris des membres et fil du Club |
| `http` | Appels à l'API WordPress (images fournies par le champ `spi_images`) |
| `extended_image` | Visionneuse avec zoom et cache des images |
| `share_plus` | Partage natif d'images |
| `shared_preferences` | Mémorisation du mode jour / nuit, des sources, du pas du calculateur, du format de capteur et des lieux de l'outil heure dorée |
| `geolocator` | Position approximative du téléphone (outil heure dorée), lue à la demande et jamais transmise |
| `camera` | Viseur et photo de l'outil prise de vue (avec la rafale d'images du viseur) |
| `image` | Lecture des EXIF et traitements des simulations (Dart pur) |
| `google_mlkit_subject_segmentation` | Détourage du sujet sur le téléphone, pour simuler le flou de l'arrière-plan |
| Géoplateforme (IGN, ex-API Adresse) | Recherche d'une commune par son nom (outil heure dorée), sans clé |
| `url_launcher` | Ouverture du site du club et des lieux dans l'app de cartes |

---

## 📁 Structure du projet

Organisation de type MVC : les services (`service/`) ne contiennent aucun code d'interface, les écrans (`interface/`) affichent les données et les messages.

```
lib/
├── main.dart                          # Point d'entrée, thèmes jour / nuit, navigation à 4 onglets
├── spi_colors.dart                    # Couleurs de marque et palette par thème (context.spi)
├── interface/
│   ├── appbar_accueil.dart            # Barre d'app : logo (retour accueil), site, jour / nuit, compte
│   ├── bottom_nav.dart                # Nav basse : Albums · Mes favoris · Outils · Club
│   ├── onglet_albums.dart             # Onglet Albums : choix de la source, catégories
│   ├── album_list.dart                # Accueil mosaïque (photo à la une + albums)
│   ├── sources_screen.dart            # Sources de photos (galeries des adhérents)
│   ├── album_details_screen.dart      # Écran d'un album (photos chargées à l'ouverture si besoin)
│   ├── build_grid_view.dart           # Grille de photos
│   ├── build_page_view.dart           # Visionneuse plein écran
│   ├── wallpaper_preview_screen.dart  # Aperçu et pose du fond d'écran
│   ├── favoris_screen.dart            # Mes favoris
│   ├── club_screen.dart               # Le Club
│   ├── club_event_banner.dart         # Bandeau « Prochain rendez-vous »
│   ├── agenda_screen.dart             # Agenda du Club
│   ├── dates_agenda.dart              # Dates en français (sans dépendance intl)
│   ├── compte_sheet.dart              # Panneau « Mon compte » (dont suppression du compte)
│   ├── textes_compte.dart             # Textes de la suppression du compte
│   ├── connexion_requise.dart         # Invitation à se connecter
│   └── outils/
│       ├── outils_screen.dart         # Onglet Outils : liste des outils
│       ├── widgets_outils.dart        # Barre, disposition et cartes de réglage communes
│       ├── calculateur_exposition_screen.dart  # Calculateur d'exposition
│       ├── vignette_exposition.dart   # Illustration dessinée des effets des réglages
│       ├── textes_exposition.dart     # Textes du calculateur (fonctions pures)
│       ├── profondeur_champ_screen.dart  # Profondeur de champ
│       ├── schema_profondeur.dart     # Schéma de la zone nette
│       ├── textes_profondeur.dart     # Textes de la profondeur de champ (fonctions pures)
│       ├── capteurs_focales_screen.dart  # Capteurs et focales (dont « Votre téléphone »)
│       ├── visuels_capteurs.dart      # Schéma de l'angle de champ, cadrage sur une photo
│       ├── textes_capteurs.dart       # Textes des capteurs et focales (fonctions pures)
│       ├── balance_blancs_screen.dart # Balance des blancs (Découverte, Défi, Pipette)
│       ├── textes_balance.dart        # Textes de la balance des blancs (fonctions pures)
│       ├── capteur_image_screen.dart  # Du capteur à l'image (parcours en six pages)
│       ├── textes_raw.dart            # Textes du capteur à l'image (fonctions pures)
│       ├── heure_doree_screen.dart    # Heure dorée et heure bleue
│       ├── frise_soleil.dart          # Frise de la journée et flèche de direction
│       ├── choix_lieu.dart            # Choix du lieu (position, recherche, lieux enregistrés)
│       ├── boussole_directe.dart      # Boussole en direct (cadran, consigne, étalonnage)
│       ├── prise_de_vue_screen.dart   # Prise de vue : viseur et photo
│       ├── examen_photo.dart          # Simulation des réglages sur la photo (avant / après)
│       ├── textes_prise_de_vue.dart   # Textes de la prise de vue (fonctions pures)
│       └── textes_soleil.dart         # Textes de l'heure dorée (fonctions pures)
└── service/
    ├── outils/
    │   ├── exposition.dart            # Calcul d'exposition en tiers d'IL (Dart pur)
    │   ├── preferences_calculateur.dart  # Pas de réglage mémorisé
    │   ├── profondeur_champ.dart      # Zone nette et hyperfocale (Dart pur)
    │   ├── preferences_profondeur.dart   # Format de capteur mémorisé
    │   ├── capteurs.dart              # Capteurs, focales et ouvertures équivalentes, angles (Dart pur)
    │   ├── objectifs.dart             # Objectifs du téléphone : lecture, équivalents (Dart pur)
    │   ├── objectifs_service.dart     # Lecture des objectifs (MethodChannel Android)
    │   ├── balance_blancs.dart        # Couleur des lumières, corrections, défi, pipette (Dart pur)
    │   ├── preferences_balance.dart   # Meilleur score du défi mémorisé
    │   ├── pixels_photo_service.dart  # Pixels d'une photo embarquée (pipette, capteur à l'image)
    │   ├── raw.dart                   # Capteur, Bayer, dématriçage, courbe, RAW et JPEG (Dart pur)
    │   ├── soleil.dart                # Position du soleil, heure dorée et heure bleue (NOAA, Dart pur)
    │   ├── lieux.dart                 # Lieux : modèle, réponses de la Géoplateforme, fuseaux
    │   ├── lieux_service.dart         # Lieu courant, lieux enregistrés, recherche, position
    │   ├── boussole.dart              # Lecture de la boussole native (EventChannel)
    │   ├── prise_de_vue.dart          # Appareil photo, photo et rafale du viseur
    │   ├── exif_photo.dart            # Réglages réels lus dans les EXIF
    │   ├── simulation.dart            # Paramètres des simulations (Dart pur)
    │   ├── traitement_image.dart      # Rafale, flou, gain, grain (Dart pur)
    │   ├── atelier_simulation.dart    # Rendu des simulations dans des isolates, caches
    │   └── detourage.dart             # Détourage du sujet (ML Kit)
    ├── sources/
    │   ├── modeles.dart               # Album, PageAlbums, SourceConfig, Categorie
    │   ├── source_photos.dart         # Interface commune des sources de photos
    │   ├── source_lychee.dart         # Galeries Lychee 6+ (api/v2, session visiteur)
    │   ├── source_piwigo.dart         # Galeries Piwigo (ws.php, accès invité)
    │   ├── source_spiphoto.dart       # Albums de spiphoto.fr (API WordPress, cache 1re page)
    │   └── sources_service.dart       # Sources choisies, liste des galeries d'adhérents
    ├── agenda_service.dart            # Calendrier du club (iCal : récurrences, dates exclues)
    ├── image_wp_info.dart             # Modèle ImageWpInfo
    ├── auth_service.dart              # Connexion Google / Firebase Auth
    ├── favorites_service.dart         # Favoris et fil du Club (Firestore)
    ├── firestore.rules                # Règles de sécurité Firestore (référence)
    ├── theme_service.dart             # Choix jour / nuit persistant
    ├── share_service.dart             # Partage d'images
    ├── galerie_service.dart           # Enregistrement dans la galerie (MethodChannel Android)
    └── wallpaper_service.dart         # Fond d'écran (MethodChannel Android)

android/app/src/main/kotlin/.../MainActivity.kt   # Pose du fond d'écran (recadrage), moteur Flutter en cache
android/app/src/main/kotlin/.../Boussole.kt       # Cap du téléphone pour la boussole en direct
android/app/src/main/kotlin/.../Galerie.kt        # Enregistrement d'une photo dans la galerie (MediaStore)
android/app/src/main/kotlin/.../Objectifs.kt      # Focales et capteurs des caméras (Camera2, sans permission)
test/
├── agenda_service_test.dart           # Lecture du calendrier iCal
├── exposition_test.dart               # Calcul d'exposition, effets, mode du boîtier
├── textes_exposition_test.dart        # Textes du calculateur
├── profondeur_champ_test.dart         # Zone nette, hyperfocale, changement de format
├── textes_profondeur_test.dart        # Textes de la profondeur de champ
├── capteurs_test.dart                 # Équivalences, angles de champ, crans, passage à la profondeur
├── textes_capteurs_test.dart          # Textes des capteurs et focales
├── objectifs_test.dart                # Objectifs du téléphone (valeurs relevées sur un Xiaomi)
├── balance_blancs_test.dart           # Couleur des lumières, mireds, défi, pipette
├── textes_balance_test.dart           # Textes de la balance des blancs
├── raw_test.dart                      # Mosaïque, dématriçage, quantification, RAW contre JPEG
├── textes_raw_test.dart               # Textes du capteur à l'image
├── soleil_test.dart                   # Heure dorée et bleue (Forges-les-Eaux, régions polaires)
├── lieux_test.dart                    # Lieux, réponses de la Géoplateforme, heure de Paris
├── textes_soleil_test.dart            # Textes de l'heure dorée
├── boussole_test.dart                 # Boussole : événements natifs, angle relatif, consignes
├── simulation_test.dart               # Paramètres des simulations, réglages de départ
├── exif_photo_test.dart               # Lecture des EXIF
├── traitement_image_test.dart         # Rafale, rotation, gain, grain, flou, masque
├── textes_prise_de_vue_test.dart      # Textes de la prise de vue
├── favorites_service_test.dart        # Favoris et fiches du Club
├── image_wp_info_test.dart            # Modèle des images WordPress
├── sources_test.dart                  # Sources de photos (modèles, spiphoto.fr)
├── source_lychee_test.dart            # Source Lychee (réponses réelles dans fixtures/)
├── sources_service_test.dart          # Sources choisies et galeries d'adhérents
├── source_piwigo_test.dart            # Source Piwigo (réponses réelles dans fixtures/)
├── fixtures/                          # Réponses JSON publiques (galeries, Géoplateforme)
└── theme_service_test.dart            # Mode jour / nuit

firestore_test/                        # Règles Firestore testées dans l'émulateur (Node)

assets/
├── icons/
│   └── mon_logo1.png                  # Logo de l'application
└── outils/
    └── cadrage.jpg                    # Photo du cadrage par capteur (outil capteurs et focales)
```

---

## 📲 Téléchargement

> 🧪 **Version 1.11.0 (outil prise de vue : photo et simulation des réglages, après l'heure dorée et la suppression du compte de la 1.10.0) en test interne sur le Play Store.** Une publication publique est prévue ensuite, sous un nouveau nom choisi avec les adhérents.

| Public | Lien |
|---|---|
| 👥 **Membres SPIPHOTO** | Play Store du Workspace SPIPHOTO (accès réservé aux comptes @spiphoto.fr) |
| 🌍 **Visiteurs / Développeurs** | [⬇️ Télécharger l'APK](../../releases/latest) — voir les Releases GitHub |

> ⚠️ Pour installer l'APK sur Android, activez **"Sources inconnues"** dans les paramètres de sécurité de votre appareil. La connexion, les favoris et le Club restent réservés aux comptes @spiphoto.fr.

---

## 🚀 Installation & lancement (développement)

### Prérequis

- [Flutter SDK](https://flutter.dev/docs/get-started/install) récent (testé avec **Flutter 3.47.8**) — le projet utilise Gradle 9.3.1, Android Gradle Plugin 9.1.0 et Kotlin 2.4.0, les versions des modèles de Flutter
- Android Studio et un SDK Android
- Un appareil Android ou un émulateur

### Étapes

```bash
# Cloner le projet
git clone https://github.com/manubarnum/spiphoto_app.git
cd spiphoto_app

# Installer les dépendances
flutter pub get

# Lancer l'application
flutter run

# Lancer les tests
flutter test
```

---

## 🏗️ Générer l'application

```bash
# Bundle pour le Play Store (signé avec la clé de android/key.properties)
flutter build appbundle --release

# APK de release, optimisés par architecture
flutter build apk --split-per-abi

# ou APK universel (compatible tous appareils)
flutter build apk
```

Les fichiers générés se trouvent dans :
```
build/app/outputs/bundle/release/app-release.aab   # Bundle Play Store
build/app/outputs/flutter-apk/
├── app-arm64-v8a-release.apk   # Appareils récents (recommandé)
├── app-armeabi-v7a-release.apk # Appareils anciens
└── app-release.apk              # APK universel
```

> 🔑 `android/key.properties` (clé de signature) n'est pas versionné : il doit être présent sur la machine qui génère la version de release.
> Avant d'envoyer une nouvelle version sur le Play Store, augmentez le numéro après le `+` dans `pubspec.yaml` (`version: x.y.z+N`).

### Repérer une version envoyée

Pour retrouver le code exact d'une version envoyée sur le Play Store, posez une étiquette Git (`v1.6.0+4`, etc.) sur le commit qui a servi à la construire :

```bash
git tag -a v1.6.0+4 -m "Version 1.6.0+4 envoyée en test interne"
git push origin v1.6.0+4
```

---

## 📱 Plateformes supportées

| Plateforme | Statut |
|---|---|
| Android | ✅ Supporté |
| iOS | ⚠️ Non configuré (pas de configuration Firebase iOS, pas de fond d'écran) |
| Web / macOS / Linux / Windows | ⚠️ Non maintenu |

> ⚠️ La fonctionnalité **fond d'écran** utilise un `MethodChannel` natif (`fr.enkirche/wallpaper`) disponible uniquement sur Android.

---

## ⚙️ Configuration

### WordPress

L'URL de l'API est définie dans `lib/service/sources/source_spiphoto.dart`. Les albums sont chargés par pages de 10, avec le nom de l'auteur, en ne demandant que les champs utiles :

```dart
'https://www.spiphoto.fr/wp-json/wp/v2/posts?_embed=author'
    '&_fields=id,link,title.rendered,spi_images,_links.author,_embedded'
    '&_spi_gz=1&page=$page'
```

`_spi_gz=1` demande à l'extension « SPIPHOTO Site » du site de servir la réponse sous un type que le serveur compresse en gzip (environ 95 % de données en moins).

### Firebase

- `android/app/google-services.json` contient la configuration du projet Firebase.
- La connexion est limitée au domaine **@spiphoto.fr** (`lib/service/auth_service.dart`).
- Les règles de sécurité Firestore sont gardées pour référence dans `lib/service/firestore.rules` ; elles se déploient depuis la console Firebase. Le compteur `favoriteCount` d'une fiche ne bouge qu'avec la création ou la suppression de l'événement du membre dans le même lot.
- Avant de les publier, les vérifier dans l'émulateur (Node et Java requis) : `cd firestore_test && npm install && npm test`. Les scénarios (ajout, retrait, idempotence, écritures directes refusées, suppression de tous ses favoris, favori orphelin ou d'ancien format) reprennent les lots d'écritures de l'appli et du site.
- Collections utilisées :

| Collection | Contenu |
|---|---|
| `favoriteEvents/{uid}_{mediaId}` | Un favori : `userId`, `mediaId`, `photoPath`, `vignettePath`, `ecranPath`, `createdAt`, et `userName`, `userPhoto`, `albumTitle` (affichés dans le Club) |
| `photoStats/{mediaId}` | Fiche partagée d'une photo : `favoriteCount`, `lastAddedAt`, chemins de la photo, `albumTitle`, et `membres.{uid}` (`nom`, `photo`, `ajout`) qui alimente le fil du Club |

`mediaId` est l'identifiant du média WordPress. Les `*Path` sont relatifs au dossier `/wp-content/uploads/` : chaque client y ajoute son domaine, ce qui fait fonctionner les favoris sur le site local comme en production.

### API WordPress : champ `spi_images`

Les photos d'un album sont lues dans le champ `spi_images` des articles, ajouté par l'extension WordPress « SPIPHOTO Site » (dépôt `spiphoto-site`, `includes/app-api.php`) : pour chaque photo, `id`, `vignette` (320 px), `ecran` (1920 px max) et `original`. Si l'extension est désactivée, les albums s'affichent vides.

> 🔐 Si l'app est signée par le Play Store (Play App Signing), déclarez l'empreinte **SHA-1** de la clé de signature Play dans la console Firebase, sans quoi la connexion Google échoue dans la version installée depuis le Store.

### Agenda du Club

L'adresse du flux iCal public du calendrier Google est définie dans `lib/service/agenda_service.dart` (`_icsUrl`). Le calendrier doit rester public pour que l'app puisse le lire, sans connexion.

### Mode jour / nuit

Le choix est enregistré sous la clé `spiphoto-theme` (`light` / `dark`), comme sur le site. Sans choix enregistré, l'app suit le réglage du téléphone.

---

## 📝 À faire

Pour la prochaine version :

- **Mode jour dans la visionneuse et l'aperçu du fond d'écran** : ces deux écrans restent sombres en mode jour (`build_page_view.dart`, `wallpaper_preview_screen.dart` utilisent des couleurs fixes). Garder le fond noir derrière les photos pour les mettre en valeur, mais faire suivre le thème à l'habillage (barres, boutons, réglages, cartes).

---

## 🤝 Contribution

Ce projet est développé pour le club **SPIPHOTO**. Les contributions sont les bienvenues — ouvrez une issue ou une pull request !

---

## 📄 Licence

Ce projet est sous licence **MIT** — voir le fichier [LICENSE](LICENSE) pour plus de détails.

© 2024 SPIPHOTO — Emmanuel ENKIRCHE
