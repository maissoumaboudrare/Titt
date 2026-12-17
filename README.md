# Titt 0.2.0

Encoche personnalisable pour Mac Apple Silicon, macOS 14 ou plus récent. SwiftUI et AppKit. Licence MIT. **Préversion** en français.

## Installer

[Télécharger le ZIP Apple Silicon](https://github.com/maissoumaboudrare/Titt/releases/download/v0.2.0/Titt-0.2.0-arm64.zip). Décompresser, quitter Titt si nécessaire et ouvrir **Installer.command**. Le script installe dans ~/Applications, vérifie la signature locale, lance un contrôle graphique d’ouverture et de repli, puis ouvre Titt. Lors d’une mise à jour, la version précédente est sauvegardée et restaurée si le contrôle échoue. L’application n’est pas notariée par Apple. Si macOS refuse le binaire téléchargé, compiler depuis les sources avec Xcode récent.

~~~sh
git clone https://github.com/maissoumaboudrare/Titt.git
cd Titt
bash Installer.command
~~~

Survoler le centre supérieur de l’écran, ou cliquer sur l’œil de la barre des menus. Épingler pour maintenir ouvert. Le chevron replie le panneau. Le clic droit ouvre les réglages. Glisser les icônes de navigation pour les déplacer. Faire défiler la colonne de droite des réglages pour masquer les onglets et choisir les widgets de l’accueil.

## Utilisation et autorisations

| Panneau | Fonctionnement |
| --- | --- |
| Musique | Choisir Deezer dans Chrome ou Safari, ouvrir un seul onglet www.deezer.com et activer le suivi. Accepter Automatisation pour le navigateur. Les scripts lisent les URL jusqu’au premier onglet Deezer et en récupèrent le titre. Les commandes ciblent le lecteur actif de macOS. |
| Deezer intégré | Sélectionner la source intégrée et cliquer sur la flèche. La fenêtre WebKit permet la connexion sur le site. La fermer masque le lecteur. Le bouton Fermer dans Titt arrête la session de lecture. Le titre, la pochette, la durée, la position, les paroles et le prochain titre dépendent des données exposées par la page. Le site peut refuser la lecture protégée ou la connexion externe dans WebKit. Dans ce cas utiliser Chrome ou Safari. |
| Audio | Musique et Spotify utilisent AppleScript. Le volume et la position s’appliquent au lecteur compatible sélectionné. La sélection de sortie audio s’applique au Mac. |
| Agenda | Autoriser Calendrier pour afficher les sept prochains jours, filtrer par jour et rejoindre une réunion reconnue. EventKit exige un accès complet pour la lecture. Titt ne modifie aucun événement. iCloud, Google et Exchange restent synchronisés par Calendrier. |
| Fichiers | Glisser depuis le Finder ou choisir Ajouter. Les chemins sont enregistrés localement. Double-clic pour ouvrir, glisser pour récupérer, croix pour retirer la référence. AirDrop ouvre le partage système. Conversion dans le dossier source par sips pour PNG/JPEG/PDF, textutil pour TXT, avconvert pour MP4 selon la compatibilité du fichier. |
| Focus | Minuteur, reprise après fermeture, quatre périodes de 25 min alternées avec trois pauses de 5 min et une dernière de 15 min. Entrée ajoute une tâche, le cercle la retire. |
| Notes | Texte local. Historique facultatif des quinze derniers textes copiés, en mémoire uniquement. Certains secrets peuvent être copiés comme du texte ordinaire. |
| Prompteur | Coller un script et cliquer sur Lire. Le bouton Voix ouvre le micro pour faire avancer le texte quand le niveau sonore dépasse le seuil. Aucun enregistrement ni transcription. |
| Miroir | Caméra activée à la demande et arrêtée à la sortie du panneau. |
| Activités | Détection facultative des appareils Bluetooth appairés connectés et des fichiers partiels de Téléchargements toutes les cinq secondes. |
| Terminal | Chaque commande saisie est lancée après Entrée dans un nouveau processus zsh non interactif avec les droits de l’utilisateur. Choisir le répertoire avec le bouton de dossier. |
| Messages | Lecture facultative de 25 textes iMessage individuels compatibles dans chat.db en lecture seule. La protection de macOS peut bloquer cette opération. Le brouillon est transmis à Messages, qui garde la confirmation d’envoi. |
| Agents | Après installation, choisir Codex ou Claude Code et copier le fragment de configuration. Le fusionner dans le fichier indiqué en conservant les règles existantes. Vérifier la confiance du hook dans l’agent. La demande apparaît dans un panneau indépendant sous la caméra. Une autorisation exige deux clics. Après 45 secondes sans réponse, le choix revient à l’agent. |

Aucun réglage de sécurité, fichier de configuration d’agent ou compte n’est modifié automatiquement. Les réglages, tâches, chemins et textes restent dans les préférences macOS, sans chiffrement applicatif. Aucune télémétrie. Le lecteur WebKit utilise le réseau et les cookies du site. Les autorisations peuvent être redemandées après une recompilation.

## Validation et limites

- **bash test.sh** exécute 33 contrôles Swift et, si Node est disponible, 11 vérifications du JavaScript Deezer avec des données simulées.
- **bash render.sh** teste une base Messages fictive, une commande locale, 100 transitions du modèle, le rendu des 13 panneaux et les conversions JPEG, PDF et TXT. Les images restent dans build et ne doivent pas être publiées si elles contiennent des données personnelles.
- **bash build.sh** compile build/Titt.app pour ARM64 et applique une signature ad hoc.
- La session de compilation est sans écran. La validation graphique, les comptes réels, la lecture audio protégée, le micro, la caméra, le Bluetooth, AirDrop, MP4 et les approbations des agents en conditions réelles restent à confirmer.

Cette implémentation indépendante s’appuie sur la [présentation publique de NotchNook](https://getnotchnook.com/fr/) et le [journal des versions](https://getnotchnook.com/whats-new). La parité n’est pas complète. Il manque notamment le mixage universel par application, les niveaux de batterie des AirPods, la progression précise des téléchargements, le suivi mot par mot du prompteur, le terminal interactif, les pièces jointes et conversations de groupe iMessage et la mise à jour automatique. Un seul écran est sélectionnable à la fois.

Pour désinstaller, désactiver l’ouverture à la connexion, retirer les éventuels hooks Titt, quitter et déplacer l’application dans la Corbeille. Les préférences sont conservées. Pour les effacer après avoir sauvegardé notes et tâches, quitter puis exécuter « defaults delete com.imiximik.titt ».
