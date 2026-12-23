# Titt

**0.5.0 · Préversion pour Mac Apple Silicon · macOS 14 ou ultérieur · MIT**

Titt place les commandes musicales, l’agenda, les fichiers et les outils de concentration sous la caméra du Mac. L’interface est en français. SwiftUI et AppKit assurent l’affichage. Les données restent sur le Mac, sauf les échanges nécessaires aux services que tu utilises.

[Télécharger le ZIP](https://github.com/maissoumaboudrare/Titt/releases/download/v0.5.0/Titt-0.5.0-arm64.zip) · [DMG](https://github.com/maissoumaboudrare/Titt/releases/download/v0.5.0/Titt-0.5.0-arm64.dmg) · [Versions et empreintes](https://github.com/maissoumaboudrare/Titt/releases/tag/v0.5.0)

## Installation et mise à jour

1. Quitte Titt depuis le menu de l’œil si l’application est déjà ouverte.
2. Décompresse le ZIP ou monte le DMG. Ouvre **Installer.command**. L’installation se fait dans `~/Applications/Titt.app`, sans administrateur.
3. Le script contrôle la signature locale et le lancement. Il conserve l’ancienne version dans `~/Applications/Titt-…-backup.app` et la rétablit si le contrôle échoue. Pour revenir manuellement en arrière, quitte Titt, déplace la nouvelle copie hors d’Applications et renomme la sauvegarde en `Titt.app`. Les préférences sont partagées entre versions.

L’application est signée localement, sans certificat Developer ID ni notarisation Apple. Si macOS refuse le téléchargement, laisse ses protections actives et compile le tag depuis une copie de confiance avec Xcode 26 ou plus récent. La chaîne de validation utilisée est décrite dans [Tests](docs/TESTS.md).

~~~sh
git clone --branch v0.5.0 https://github.com/maissoumaboudrare/Titt.git
cd Titt
bash Installer.command
~~~

## Premiers pas

Survole ou clique en haut de l’écran. Le menu de l’œil ouvre aussi Titt. L’épingle garde le panneau ouvert, le chevron le replie. La barre flottante donne accès aux outils, le bouton **…** révèle les autres panneaux. Un clic droit puis **Modifier les widgets** ouvre les quatre colonnes. Déplace les poignées, ajuste les curseurs puis clique sur Terminer. La roue dentée ouvre les préférences.

- **Musique** · Clique sur les curseurs en haut du lecteur pour choisir Deezer, activer le suivi et retrouver **Playlists**. Dans Chrome ou Safari, ouvre un seul onglet Deezer. L’accès avancé est facultatif. Pour importer tes playlists, affiche-les dans Deezer puis utilise **Importer**, coche les listes et clique sur **Ajouter**, ou colle un lien. Le bouton de lecture apparaît si Deezer expose la commande de la playlist ouverte. Le volet Paroles accepte aussi un fichier LRC local. Consulte le [guide Deezer](docs/MUSIQUE.md) pour les différences entre les lecteurs.
- **Agenda** · Choisis une date dans le mois et saisis une tâche locale, même sans accès aux événements. Connecte les calendriers configurés dans macOS. Les boutons + et crayon servent aux événements simples. Pour les séries et invitations, ouvre Calendrier.
- **Fichiers** · Dépose des fichiers, colle des références ou utilise +. La poche garde les chemins après fermeture. Session est temporaire. La croix retire la référence. Les conversions et archives sont créées à côté du fichier original. Le dépôt propose aussi AirDrop et Convertir. Le bouton de téléchargement accepte un lien vidéo HTTPS direct. Les ciseaux créent un extrait. Les vidéos téléchargées et extraits sont enregistrés dans `~/Library/Application Support/Titt/Vidéos`.
- **Focus** · Fais glisser la graduation du minuteur à l’arrêt. Le panneau propose aussi les cycles Pomodoro, plusieurs minuteurs nommés, les tours du chronomètre et les tâches terminées. Dans Productivité, choisis un fichier audio local puis active la boucle pendant les phases de travail du Pomodoro.
- **Presse-papiers** · Active l’historique dans Notes. Retrouve les 50 derniers textes en mémoire via le menu de l’œil ou ⌃⌥V si les raccourcis sont actifs. Filtre, épingle ou clique pour recopier. Les favoris disparaissent avec les extraits. Un texte ordinaire peut contenir un secret.
- **Notes et prompteur** · Le bouton d’agrandissement ouvre le carnet de notes. Ajoute une note avec +, puis utilise Aperçu pour afficher le gras, l’italique et le code Markdown. Dans le prompteur, lance la lecture puis choisis **Voix** pour suivre le niveau sonore ou les mots en français. Le suivi des mots nécessite le modèle local de macOS.
- **Activités** · Le suivi du Bluetooth et des téléchargements est facultatif. Clique sur Batteries pour demander les niveaux disponibles. Une taille partielle ne donne pas une estimation du temps restant.
- **Terminal** · Clique sur Ouvrir zsh. La session interactive reste ouverte quand tu changes de panneau. Ctrl+C interrompt une commande. Fermer termine la session. Le terminal est textuel et ne convient pas aux éditeurs plein écran ni à la saisie de secrets.
- **Messages et agents** · La lecture de Messages est déclenchée manuellement. Les brouillons restent à envoyer dans Messages. Pour Claude Code ou Codex, copie et fusionne le fragment du panneau Agents selon le [guide des permissions](docs/PERMISSIONS.md).

Aucun compte Titt, serveur applicatif, quota d’usage, publicité ni télémétrie. Deezer et les autres services conservent leurs propres abonnements, permissions et limites. La préversion ne revendique pas la parité complète avec NotchNook Pro.

## Désinstallation

Désactive le lancement à la connexion, retire uniquement les entrées de hooks Titt éventuellement ajoutées et quitte Titt. Déplace l’application et ses sauvegardes inutiles dans la Corbeille. Les fichiers d’origine et les conversions restent en place. Conserve ou déplace les vidéos du dossier indiqué ci-dessus avant de supprimer ses contenus. Pour supprimer aussi les préférences, sauvegarde d’abord notes, tâches, playlists et scripts, puis exécute volontairement `defaults delete com.imiximik.titt` lorsque Titt est fermé. Les données de site WebKit sont séparées des préférences. Déconnecte-toi de Deezer dans le lecteur intégré avant de le retirer.

## Développement

~~~sh
bash test.sh
bash Tests/webkit.sh
bash Tests/video.sh
bash render.sh
bash build.sh
bash Tests/install.sh
~~~

[Architecture et alternatives](docs/ARCHITECTURE.md) · [Permissions](docs/PERMISSIONS.md) · [Tests](docs/TESTS.md) · [Matrice de parité](docs/PARITE.md) · [Changements](CHANGELOG.md) · [Licence](LICENSE)
