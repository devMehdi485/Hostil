# Hostil

Le jeu de soirée dont l'animateur est une IA. Une personne crée la partie, ses amis la rejoignent avec un code à 4 lettres, et Mehdi Hostil prend l'antenne : il invente les manches, juge les réponses, distribue les points et chambre tout le monde. De 3 à 8 joueurs, 15 à 20 minutes, jamais deux fois la même émission.

![Bandeau](store/images/bandeau-1024x500.png)

| Dossier | Contenu |
| --- | --- |
| `app/` | L'application Flutter (Android d'abord) |
| `server/` | Le serveur de jeu : Node, WebSockets, SQLite, IA animatrice, vérification des achats |
| `store/` | La fiche Google Play complète : textes, images, produits, formulaires |
| `.github/workflows/` | Vérifications automatiques et fabrication de l'AAB signé |

## Essayer en cinq minutes

Il faut Node 22.13 ou plus et Flutter 3.50.4.

```bash
cd server
npm install
cp .env.example .env        # facultatif : sans clé d'IA, l'animateur puise dans sa bibliothèque locale
npm run dev                 # http://localhost:8080
```

```bash
cd app
flutter run                                                        # émulateur Android
flutter run --dart-define=SERVER_URL=http://192.168.1.20:8080      # téléphone sur le même Wi-Fi
```

Pas trois téléphones sous la main ? Crée une partie dans l'app, puis invite des robots :

```bash
cd server
npm run bots -- RFKT 4      # quatre robots rejoignent le salon RFKT
npm run bots -- --show 5    # cinq robots jouent une émission entière, sans l'app
```

Autres réglages utiles : `GAME_SPEED=0.3` accélère les étapes, `MIN_PLAYERS=1` permet de jouer seul, `--dart-define=FAKE_STORE=true` remplace Google Play par une boutique factice (le serveur doit être en `BILLING_MODE=test`). Dans l'app, sept touches sur le numéro de version, en bas des réglages, permettent de changer de serveur.

## Mettre le serveur en ligne

`server/` contient un `Dockerfile` qui marche chez n'importe quel hébergeur de conteneurs, et un `fly.toml` pour Fly.io :

```bash
cd server
fly launch --copy-config --no-deploy          # choisir un nom d'application
fly volumes create hostil_data --region cdg --size 1
fly secrets set A2AGENT_API_KEY=… PUBLISHER_NAME="…" SUPPORT_EMAIL=… \
  GOOGLE_SERVICE_ACCOUNT_JSON="$(base64 -w0 compte-de-service.json)"
fly deploy
```

- **Une seule machine, toujours allumée.** Les salons vivent en mémoire : un redémarrage ferme les parties en cours. C'est suffisant pour des centaines de salons simultanés ; au-delà, il faudra répartir les salons par code entre plusieurs machines.
- Les pages `/confidentialite`, `/conditions` et `/aide` sont servies par le serveur avec `PUBLISHER_NAME` et `SUPPORT_EMAIL`.
- Deux services d'IA possibles : A2Agent (`A2AGENT_API_KEY`, `A2AGENT_MODEL`) ou Anthropic (`ANTHROPIC_API_KEY`). Avec A2Agent, prends un modèle qui sait lire une image, sinon la manche de dessin est jugée par la bibliothèque locale. `kimi-k2.5` a été retenu à l'essai : drôle, rapide, et il lit les dessins. Aucun modèle essayé n'étant fiable sur les faits, les questions des manches Bluff et Quiz viennent alors de la bibliothèque du jeu (34 et 46 questions). La page `/confidentialite` nomme le service branché.
- Avec Anthropic, `ANTHROPIC_MODEL` vide : le serveur prend au démarrage le modèle le plus récent de la famille `ANTHROPIC_MODEL_FAMILY` (`opus`, `sonnet` ou `haiku`). En production, mieux vaut fixer un identifiant précis.
- `AI_DAILY_CALL_LIMIT` plafonne la dépense. Au-delà, l'animateur passe sur sa bibliothèque locale. Pose aussi une limite de dépense chez le fournisseur.

### Serveur d'essai gratuit, pour jouer à distance

[Déployer sur Render](https://render.com/deploy?repo=https://github.com/devMehdi485/Hostil) : le lien lit `render.yaml`, demande la clé API (rangée chez Render, jamais dans le dépôt ni dans l'app) et met le serveur en ligne à Francfort. Puis l'app d'essai :

```bash
cd app
flutter build apk --release --target-platform android-arm,android-arm64 \
  --dart-define=SERVER_URL=https://hostil-plateau-q7m4.onrender.com --dart-define=FAKE_STORE=true
```

- L'offre gratuite s'endort après 15 minutes sans joueur et met environ une minute à se réveiller. Au réveil, la base est vide : les comptes et les achats factices repartent de zéro. C'est pour les essais, pas pour la sortie.
- La boutique y est factice (`BILLING_MODE=test`) : tout s'y débloque sans payer.
- `/healthz` dit si l'IA est branchée (`"ia":"ia"`), sinon pourquoi (`derniereErreurIA`).

## Fabriquer l'application signée

```bash
cd app
tool/keystore.sh            # une seule fois : crée la clé d'envoi, hors du dépôt
flutter build appbundle --release --dart-define=SERVER_URL=https://ton-serveur
# → build/app/outputs/bundle/release/app-release.aab
```

Sans `SERVER_URL`, l'app cherche un serveur local : ce réglage est indispensable. Pour chaque nouvel envoi, augmente le numéro après le `+` de `version` dans `pubspec.yaml`. Le workflow « Publication » fait la même chose sur GitHub (variable et secrets décrits en tête du fichier).

Régénérer les visuels après un changement de design :

```bash
flutter test tool/render/brand.dart     # icônes, écran de lancement, bandeau
flutter test tool/render/store.dart     # captures de la fiche
flutter test tool/render/screens.dart   # tous les écrans, dans build/render/ (options en tête du fichier)
```

## Tests

```bash
cd server && npm run typecheck && npm test    # règles, salons, coupures, achats, IA simulée
cd app && flutter analyze && flutter test     # reconnexion, et chaque écran sur 4 formats, en clair et en sombre
```

Les tests de mise en page affichent les instantanés d'une vraie émission (`app/test/fixtures`). Après un changement de protocole, on les régénère avec `npm run bots -- --show 8 --record fichier.json`.

### Vidéo de publicité

`app/tool/pub.sh` fabrique une pub verticale de 30 secondes (1080 × 1920, 60 images par seconde) pour TikTok, Reels et Shorts, à partir des dessins et des écrans de l'app. La musique et les bruitages sont synthétisés par `app/tool/pub_audio.py` : aucun droit à payer. Deux fins sont produites, « Bientôt sur Google Play » et « Sur Google Play ». Les textes et le rythme se règlent dans `app/tool/render/pub.dart`.

### Vérifié, et pas encore vérifié

Vérifié : les règles à 4, 6 et 8 joueurs, les coupures de réseau, les achats en mode test, 848 affichages d'écran, une partie complète entre deux apps et trois robots (coupure, podium, image à partager, revanche), et l'app Android 14 sur émulateur, version publiée comprise.

À faire avant la sortie : une vraie soirée sur de vrais téléphones, l'animateur branché sur la vraie IA (testé ici contre une fausse API), un achat réel avec un compte de test Google Play, et une écoute des sons et des voix. Avec A2Agent, vérifier aussi que ses contrats couvrent l'envoi de données de joueurs européens hors de l'Union, et relire la page de confidentialité.

## Les règles du jeu

| Manche | Principe | Points |
| --- | --- | --- |
| Quiz éclair | Trois questions à quatre choix | Jusqu'à 330 par question, selon la vitesse |
| Punchline | Compléter une amorce | L'animateur note de 100 à 1000 |
| Qui de nous ? | Vote secret pour un joueur | 700 si on vote comme la majorité, 300 pour l'élu |
| Dessin express | Un sujet absurde, une minute | L'IA regarde le dessin et note de 100 à 1000 |
| Débat de comptoir | Un camp tiré au sort, un argument, un vote | Note, votes reçus, bonus au camp vainqueur |
| Bluff | Inventer une fausse réponse, trouver la vraie | Pour la vérité trouvée et pour chaque joueur piégé |

La dernière manche compte double. Le programme est tiré au sort à chaque partie selon l'ambiance choisie, avec une durée calculée pour tomber entre 15 et 20 minutes (ou 10 en version rapide). Les sujets déjà joués par quelqu'un de la table sont écartés pendant 120 jours.

## Décisions prises en route

**Le nom et l'identité.** « Hostil » parce que l'animateur l'est. Le décor est une mire de télévision : six barres, six couleurs, une par type de manche. Un plateau change donc de couleur avec la manche, et on sait où l'on est sans lire. Rammetto One pour crier, Bricolage Grotesque pour parler. Les personnages, avatars, pictogrammes et décors sont dessinés en code, donc nets à toutes les tailles et animables ; aucune image, sauf les icônes. Les sons sont synthétisés par `app/tool/make_sounds.py`.

**Node et WebSockets plutôt que Firebase.** L'IA, les chronos et les scores doivent vivre côté serveur. Un seul processus fait tout, sans second système à configurer. **Aucun projet Firebase n'est nécessaire.**

**Un instantané complet à chaque changement.** Le serveur est seul juge et envoie à chaque joueur tout ce qu'il doit voir. Se reconnecter, c'est recevoir l'instantané suivant : aucun état à réparer. Un joueur absent garde sa place et ses points, et la partie ne l'attend pas plus que le chrono. Si la personne qui a créé la partie disparaît, une autre prend les commandes.

**L'animateur ne tombe jamais en panne.** Chaque appel à l'IA a un délai maximal et une réponse de secours tirée d'une bibliothèque écrite à la main (`server/src/content`). La manche suivante se prépare pendant que la précédente se joue, pour ne pas faire attendre.

**La modération a trois étages.** Les consignes données à l'IA (moquer la réponse, jamais la personne ni ce qu'elle est), un filtre sur tout ce que les joueurs écrivent et tout ce que l'IA produit, et un signalement accessible à chaque écran de jeu, lié à une exclusion possible du salon. Les réponses des joueurs sont transmises à l'IA comme des données, pas comme des consignes.

**Les achats sont vérifiés par le serveur** auprès de Google, puis attachés à un identifiant anonyme. Seule la personne qui crée la partie a besoin de posséder un pack ou un animateur : toute la table en profite.

| Produit | Prix conseillé |
| --- | --- |
| Pack de thème (Soirée, Culture, Foot, Entre collègues, Années 2000, Ciné & séries) | 2,99 € |
| Animateur (Mamie Josette, Coach Kévin, La Baronne) | 1,99 € |
| Pass du soir, 24 heures sans limite | 1,99 € |
| Parties illimitées | 9,99 € |
| La Totale | 19,99 € |

**Une partie gratuite par jour**, renouvelée à 6 h du matin (heure de Paris) pour ne pas couper une soirée à minuit. Elle est décomptée après la première manche : une partie ratée ne coûte rien. Rejoindre est toujours gratuit.

**Le son sort d'un seul téléphone**, celui qui a créé la partie, sinon huit musiques se décalent dans la même pièce. Chacun garde ses propres bruitages et vibrations. À distance, on active la musique et la voix sur chaque téléphone dans les réglages. La voix est la synthèse vocale du téléphone, réglée pour chaque animateur.

**Ce qui est collecté tient en peu de choses.** Pas de compte, pas de publicité, pas de statistiques. Les réponses et les dessins restent en mémoire le temps de la partie.

## Ce que coûte une partie

Une partie complète fait environ 20 appels à l'IA. Estimation, à confirmer sur de vraies parties : autour de 0,30 $ avec la famille `opus`, la moitié avec `sonnet`, moins d'un centime avec `haiku`. Une partie gratuite par jour et par joueur a donc un vrai coût : commence avec un plafond bas et regarde la consommation.

## Pistes pour la suite

- Liens d'invitation qui ouvrent directement l'app.
- Voix d'animateurs enregistrées ou générées, à la place de la synthèse du téléphone.
- Version iPhone (l'app Flutter est prête, les achats App Store restent à brancher côté serveur).
- Autres langues : les textes de l'app et la bibliothèque de secours sont en français.
