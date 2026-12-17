# Titt

Une encoche personnalisable pour Mac Apple Silicon. SwiftUI et AppKit, macOS 14 ou plus récent. Licence MIT. Version 0.1.0 expérimentale.

## Installation depuis les sources

Sur un Mac avec Xcode récent et les outils de développement Apple, lancer dans Terminal :

~~~sh
git clone https://github.com/maissoumaboudrare/Titt.git
cd Titt
bash Installer.command
~~~

Le script teste et compile dans build, signe localement, copie Titt dans ~/Applications et l’ouvre. Aucun compte développeur requis. Pour une mise à jour, quitter Titt, déplacer l’ancienne app à la Corbeille et relancer le script depuis les sources mises à jour. Pour désinstaller, désactiver l’ouverture à la connexion, quitter puis retirer l’application. Les préférences locales persistent. Pour les effacer après avoir sauvegardé notes et tâches, quitter puis utiliser la commande « defaults delete com.imiximik.titt ».

## Premiers gestes

- Survoler le centre supérieur de l’écran ou cliquer sur l’œil de la barre des menus. Utiliser l’épingle pour garder le panneau ouvert et le chevron pour le replier. Le clic droit ouvre la personnalisation. Le panneau privilégie l’écran avec encoche.
- Musique — choisir Deezer dans Chrome ou Safari, ouvrir un seul onglet www.deezer.com, lancer un morceau et activer le suivi. Accepter Automatisation pour le lecteur choisi. L’app interroge le titre d’onglet toutes les quatre secondes. Si le site affiche un titre générique, Titt ne peut pas retrouver le morceau. Spotify et Musique utilisent leurs commandes AppleScript. Les touches multimédias ciblent le lecteur actif du système, qui peut différer de la source affichée. La sélection audio change la sortie du Mac.
- Agenda — cliquer sur Connecte tes calendriers puis accorder l’accès complet demandé par EventKit pour lire les événements. Titt ne modifie aucun rendez-vous. La synchronisation iCloud, Google ou Exchange reste gérée par Calendrier. Les changements et les sept jours à venir sont relus automatiquement. Les liens HTTPS reconnus proposent de rejoindre une réunion.
- Fichiers — glisser depuis le Finder ou utiliser Ajouter. La poche garde les chemins locaux. Double-clic pour ouvrir, glisser pour récupérer, croix pour retirer la référence. Les conversions créent un nouveau fichier à côté de la source. Images vers PNG/JPEG/PDF, documents compatibles textutil vers TXT et vidéos compatibles avconvert vers MP4. AirDrop ouvre le partage système. Téléchargements liste les quinze entrées récentes sur demande.
- Focus — les durées lancent le compte à rebours. La fin déclenche un son et une indication dans l’encoche. Entrée ajoute une tâche, le cercle la retire. Le minuteur ne survit pas à la fermeture de l’app.
- Notes et prompteur — textes enregistrés localement. L’historique optionnel garde jusqu’à quinze textes copiés en mémoire. Éviter de l’activer pendant la copie de secrets. Le miroir démarre uniquement sur demande et s’arrête quand on quitte sa vue.

## Confidentialité et état du projet

Les réglages, tâches, chemins et textes sont dans les préférences macOS, sans chiffrement applicatif. Aucune télémétrie. Les scripts web examinent les URL des onglets jusqu’au premier onglet Deezer et ne renvoient que son titre. Aucun identifiant musical n’est demandé par Titt. Le navigateur gère la connexion.

Cette version est indépendante. L’analyse fonctionnelle s’appuie sur la [présentation publique](https://getnotchnook.com/fr/) et le [journal de versions](https://getnotchnook.com/whats-new). Aucun code ou visuel propriétaire repris.

| Domaine | Couverture et écarts |
| --- | --- |
| Encoche | Survol, épingle, fond translucide ou noir, cinq accents, onglets masquables. Accueil fixe, pas de réorganisation libre ni de panneau par écran. |
| Audio | Titre selon la source, commandes système et sortie. Pas de client Deezer natif, file d’attente, pochette, paroles synchronisées ou mixage par app. |
| Agenda | Consultation et liens. Pas d’édition. |
| Activités | Batterie du Mac, minuteur et téléchargements récents. Pas de suivi Bluetooth/AirPods ni de progression des téléchargements. |
| Poche et productivité | Dépôt, AirDrop, conversions limitées, presse-papiers texte, notes, tâches et durées de concentration. Pas de cycles Pomodoro automatiques. |
| Vidéo | Miroir et défilement réglable. Pas de suivi vocal. |
| Autres | Pas de terminal intégré, d’iMessage, de validation Claude Code/Codex ou de mise à jour automatique. |

## Validation

- bash test.sh vérifie les calculs, le nettoyage des titres, les domaines des réunions et Info.plist.
- bash render.sh produit des rendus de contrôle dans build avec les réglages locaux. Ces fichiers restent exclus de Git.
- bash build.sh produit build/Titt.app avec une signature ad hoc, sans notarisation Apple.

Avant une version stable, valider dans une session graphique le survol, les écrans et le plein écran, la veille, les autorisations, les changements de morceau, un événement ajouté sur un autre appareil, la caméra, le partage et les conversions. Les tests hors écran ne valident pas ces interactions.
