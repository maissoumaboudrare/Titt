# Architecture de Titt 0.4.0

## Processus et interfaces

L’exécutable arm64 cible macOS 14. Le script de compilation utilise le SDK de Xcode et ne résout aucune dépendance réseau. Le point d’entrée choisit entre l’application accessoire AppKit, un contrôle d’installation et les deux commandes de hooks. Les tests de rendu sont exclus du binaire optimisé.

| Module | Responsabilité |
| --- | --- |
| main, Windowing | NSPanel principal, poignées secondaires, connexions aux notifications d’écran, veille, EventKit et IOKit, touches globales Carbon et fenêtres d’édition |
| Root, Notch, WidgetComposer, Preferences | Composition SwiftUI, forme de la découpe, barre, colonnes, animations, deux matériaux et préférences |
| Core, Model, Focus | Règles vérifiables sans UI, état de session, cadencement commun, alertes et sérialisation |
| Media, Deezer, Desktop, MusicViews | Adaptateurs AppleScript, touches multimédias, WebKit, script de page commun, validation et vues |
| Audio, Visualizer, Meter | Écoute des changements de sortie, volumes compatibles, tap à la demande et mesure PCM en C |
| Agenda | Consultation et édition avec la même instance EKEventStore |
| FileCore, FileDrop, FileTools, Video | Routage du dépôt, téléchargement HTTPS éphémère, vérification et export AVFoundation |
| LocalTools | Panneau inférieur du presse-papiers et boucle audio locale des phases de travail |
| Widgets, Shortcuts, Voice | Fichiers, éditeurs, lancement de raccourcis, prompteur, reconnaissance locale et caméra |
| Terminal, PTY | Maître de pseudo-terminal, zsh interactif, historique de session, entrées, interruptions et sortie bornée |
| Utilities, Agents, Activities | Lecture SQLite, demandes de permission, file d’alertes et état des sessions |

## Choix techniques

- **Fenêtre.** Le rectangle est calculé dans le repère global de chaque NSScreen. La surface SwiftUI se déploie depuis le centre supérieur. La réduction du cadre AppKit attend la fin de la contraction. Les poignées rappellent la même fenêtre. Les réglages de mouvement et de transparence de macOS sont respectés. [Liquid Glass](https://developer.apple.com/documentation/swiftui/applying-liquid-glass-to-custom-views) est conditionnel.
- **État.** UserDefaults et AppStorage gardent les préférences et brouillons. Le plan du cycle est optionnel pour relire les sessions 0.2. Les échéances utilisent Date pour rattraper une veille. Une modification manuelle de l’horloge peut changer les décomptes. Le presse-papiers, les références de session et les états des agents sont en mémoire.
- **Cadencement.** Le timer commun d’une seconde a une tolérance de 150 ms. Les lectures AppleScript sont sérialisées et temporisées. Les réponses d’un lecteur remplacé sont ignorées. Dans le lecteur intégré, un script WebKit isolé signale les changements audio ou de paroles sans envoyer leur contenu. Une temporisation de 140 ms regroupe les événements. La musique en mode compact est interrogée moins souvent. Core Audio et IOKit signalent les changements. Le dossier Téléchargements a un observateur avec regroupement de 400 ms et vérification de secours. Le Bluetooth est sondé uniquement si activé. Le rapport détaillé des écouteurs est manuel.
- **Audio.** La [capture Core Audio](https://developer.apple.com/documentation/coreaudio/capturing-system-audio-with-core-audio-taps) emploie un tap privé sans couper le son et un agrégat privé temporaire. Le rappel C garde une crête atomique sans fichier, allocation ou retour Swift. Le graphe représente l’amplitude du mix. Les volumes séparés utilisent les interfaces des lecteurs. Un mixeur général demanderait une réinjection par processus avec maîtrise des horloges, du routage et des pannes de sortie. Aucun pilote audio installé.
- **Agenda.** [EventKit](https://developer.apple.com/documentation/eventkit/accessing-the-event-store) interroge la semaine courante et la plage choisie. Le filtrage raisonne en journées civiles. Les événements récurrents, détachés et avec invités ne passent pas dans l’éditeur intégré.
- **Terminal.** forkpty est isolé en C pour éviter des allocations Swift entre fork et execve. zsh démarre sans les fichiers de configuration habituels de l’utilisateur. Le PATH inclut Homebrew. Lecture non bloquante, rendu plafonné à environ 30 rafraîchissements par seconde et fenêtre de texte de 48 000 octets. Les séquences d’échappement sont filtrées. Le champ saisit des lignes visibles, sans émulation complète du terminal. La session ne survit pas à la fermeture de l’application.
- **Agents.** Le processus de permission lit la demande sur stdin et répond sur stdout. Seuls les clics dans sa propre fenêtre peuvent produire une décision. L’affichage de sessions passe par un canal distribué local distinct. Ce dernier ne transporte pas la commande ni la transcription.
- **Distribution.** La signature ad hoc vérifie la cohérence du bundle. Elle ne prouve pas l’identité de l’éditeur. Le script installe d’abord dans un répertoire adjacent, conserve l’application antérieure et teste l’interface avant d’ouvrir la copie.

## Comparaisons publiques et licences

| Projet | Licence indiquée par le dépôt consulté | Décision |
| --- | --- | --- |
| [BoringNotch](https://github.com/TheBoredTeam/boring.notch) | GPL-3.0 | Comparaison des usages de l’encoche et du lecteur |
| [NotchDrop](https://github.com/Lakr233/NotchDrop/blob/main/LICENSE) | MIT | Comparaison du bac temporaire et du partage |
| [Background Music](https://github.com/kyleneideck/BackgroundMusic) | GPL-2.0 et composants sous licences distinctes | Étude du routage et des volumes. Pas de pilote intégré |
| [mediaremote-adapter](https://github.com/ungive/mediaremote-adapter) | BSD-3-Clause | Écarté en raison de la dépendance à MediaRemote privé |
| [AudioCap](https://github.com/insidegui/AudioCap) | BSD-2-Clause | Comparaison du cycle de vie des taps publics |

Aucun code, binaire ou asset de ces projets ni de NotchNook n’est incorporé. Les composants de Titt restent sous licence MIT. L’icône du projet est dessinée par Tools/Icon.swift. Le fichier ICNS est fourni pour compiler sans générateur graphique.

## Reconstruction de l’icône

~~~sh
mkdir -p build/Titt.iconset
swiftc Tools/Icon.swift -o build/icon
build/icon build/Titt.iconset
iconutil -c icns build/Titt.iconset -o build/Titt.icns
~~~
