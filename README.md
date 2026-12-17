# Titt

**0.3.0 · Préversion pour Mac Apple Silicon · macOS 14 ou ultérieur · MIT**

Titt place les commandes musicales, l’agenda, les fichiers et les outils de concentration sous la caméra du Mac. L’interface est en français. SwiftUI et AppKit assurent l’affichage. Les données restent sur le Mac, sauf les échanges nécessaires aux services que tu utilises.

[Télécharger le ZIP](https://github.com/maissoumaboudrare/Titt/releases/download/v0.3.0/Titt-0.3.0-arm64.zip) · [DMG](https://github.com/maissoumaboudrare/Titt/releases/download/v0.3.0/Titt-0.3.0-arm64.dmg) · [Versions et empreintes](https://github.com/maissoumaboudrare/Titt/releases/tag/v0.3.0)

## Installation et mise à jour

1. Quitte Titt depuis le menu de l’œil si l’application est déjà ouverte.
2. Décompresse le ZIP ou monte le DMG. Ouvre **Installer.command**. L’installation se fait dans `~/Applications/Titt.app`, sans administrateur.
3. Le script contrôle la signature locale et le lancement. Il conserve l’ancienne version dans `~/Applications/Titt-…-backup.app` et la rétablit si le contrôle échoue. Pour revenir manuellement en arrière, quitte Titt, déplace la nouvelle copie hors d’Applications et renomme la sauvegarde en `Titt.app`. Les préférences sont partagées entre versions.

L’application est signée localement, sans certificat Developer ID ni notarisation Apple. Si macOS refuse le téléchargement, laisse ses protections actives et compile le tag depuis une copie de confiance avec Xcode 26 ou plus récent. La chaîne de validation utilisée est décrite dans [Tests](docs/TESTS.md).

~~~sh
git clone --branch v0.3.0 https://github.com/maissoumaboudrare/Titt.git
cd Titt
bash Installer.command
~~~

## Premiers pas

Survole ou clique en haut de l’écran. Le menu de l’œil ouvre aussi Titt. L’épingle garde le panneau ouvert, le chevron le replie. La barre flottante donne accès aux outils, le bouton **…** révèle les autres panneaux. Ouvre les réglages avec la roue dentée ou un clic droit.

- **Musique** · Clique sur les curseurs en haut du lecteur pour choisir Deezer, activer le suivi et retrouver **Playlists**. Dans Chrome ou Safari, ouvre un seul onglet Deezer. L’accès avancé est facultatif. Pour importer tes playlists, affiche-les dans Deezer puis utilise **Importer**, ou colle un lien. Consulte le [guide Deezer](docs/MUSIQUE.md) pour les différences entre les lecteurs.
- **Agenda** · Connecte les calendriers configurés dans macOS. Les boutons + et crayon servent aux événements simples. Pour les séries et invitations, ouvre Calendrier.
- **Fichiers** · Dépose des fichiers, colle des références ou utilise +. La poche garde les chemins après fermeture. Session est temporaire. La croix retire la référence. Les conversions et archives sont créées à côté du fichier original.
- **Focus** · Fais glisser la graduation du minuteur à l’arrêt. Le panneau propose aussi les cycles Pomodoro, plusieurs minuteurs nommés, les tours du chronomètre et les tâches terminées.
- **Notes et prompteur** · Le bouton d’agrandissement ouvre un éditeur indépendant. Dans le prompteur, lance la lecture puis choisis **Voix** pour suivre le niveau sonore ou les mots en français. Le suivi des mots nécessite le modèle local de macOS.
- **Activités** · Le suivi du Bluetooth et des téléchargements est facultatif. Clique sur Batteries pour demander les niveaux disponibles. Une taille partielle ne donne pas une estimation du temps restant.
- **Terminal** · Clique sur Ouvrir zsh. La session interactive reste ouverte quand tu changes de panneau. Ctrl+C interrompt une commande. Fermer termine la session. Le terminal est textuel et ne convient pas aux éditeurs plein écran ni à la saisie de secrets.
- **Messages et agents** · La lecture de Messages est déclenchée manuellement. Les brouillons restent à envoyer dans Messages. Pour Claude Code ou Codex, copie et fusionne le fragment du panneau Agents selon le [guide des permissions](docs/PERMISSIONS.md).

Aucun compte Titt, serveur applicatif, quota d’usage, publicité ni télémétrie. Deezer et les autres services conservent leurs propres abonnements, permissions et limites. La préversion ne revendique pas la parité complète avec NotchNook Pro.

## Désinstallation

Désactive le lancement à la connexion, retire uniquement les entrées de hooks Titt éventuellement ajoutées et quitte Titt. Déplace l’application et ses sauvegardes inutiles dans la Corbeille. Les fichiers d’origine et les conversions restent en place. Pour supprimer aussi les préférences, sauvegarde d’abord notes, tâches, playlists et scripts, puis exécute volontairement `defaults delete com.imiximik.titt` lorsque Titt est fermé. Les données de site WebKit sont séparées des préférences. Déconnecte-toi de Deezer dans le lecteur intégré avant de le retirer.

## Développement

~~~sh
bash test.sh
bash render.sh
bash build.sh
bash Tests/install.sh
~~~

[Architecture et alternatives](docs/ARCHITECTURE.md) · [Permissions](docs/PERMISSIONS.md) · [Tests](docs/TESTS.md) · [Matrice de parité](docs/PARITE.md) · [Changements](CHANGELOG.md) · [Licence](LICENSE)
