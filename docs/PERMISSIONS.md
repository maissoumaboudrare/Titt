# Données et autorisations

Les autorisations sont indépendantes. Un refus ne doit pas empêcher l’ouverture des autres outils. Titt ne change ni les paramètres de sécurité de macOS ni ceux du navigateur. Les autorisations peuvent être redemandées après une compilation locale.

| Fonction | Déclencheur et données | En cas de refus |
| --- | --- | --- |
| Agenda | Connecter demande l’accès complet EventKit pour lire et éditer. La synchronisation reste celle du compte macOS. | Aucun événement affiché. Gérer Calendrier dans Confidentialité et sécurité. |
| Deezer Web, Musique, Spotify | Activer le suivi ou lire un volume utilise les événements Apple. Le navigateur parcourt les URL des onglets pour isoler Deezer. Le script de page exige l’option JavaScript via événements Apple du navigateur. | Désactiver le suivi, utiliser le lecteur intégré ou les touches système. Le titre seul reste une intégration limitée. |
| Deezer Desktop | Avec Accessibilité déjà accordée, le suivi lit le titre de la fenêtre principale. L’option de ciblage recherche en plus les métadonnées et les boutons de la barre du lecteur Deezer et les actionne à la demande. | Le contrôle global reste soumis aux autorisations système. |
| Deezer intégré | Cookies WebKit et réseau Deezer. Les pochettes chargent depuis des hôtes Deezer autorisés. Fermer la fenêtre masque le lecteur. Le bouton stop le ferme. | Ouvrir le site dans un navigateur compatible. |
| Niveau audio | Cliquer sur la forme d’onde dans les options musique crée un tap privé du son de toutes les apps. Seule une crête est transférée à l’interface. Arrêt en quittant le panneau. | Le visualiseur peut être muet ou indisponible. Aucun fichier audio créé. |
| Bluetooth | Activer le suivi interroge les appareils appairés. Batteries lit ponctuellement le rapport Bluetooth local et conserve les niveaux disponibles en mémoire. | Liste ou niveaux vides si non fournis. |
| Fichiers | Les options du panneau utilisent le Finder et éventuellement le dossier Téléchargements. Le suivi observe ce dossier uniquement sur demande. | Dossier indisponible ou fichier introuvable. Aucune suppression de l’original. |
| Vidéos | Lien HTTPS direct demandé par l’utilisateur, session sans cookies ni identifiants. Le serveur distant voit la requête. Découpe locale et nouvelle copie dans Application Support/Titt/Vidéos. | Échec indiqué dans Fichiers. |
| Audio Pomodoro | Fichier local choisi dans Productivité, chemin mémorisé et lecture facultative pendant le travail. | Le minuteur reste utilisable. |
| Presse-papiers | Facultatif, 50 textes au maximum en mémoire, avec exclusion de types sensibles connus. Les textes ordinaires peuvent contenir des secrets. | Désactiver ou effacer dans les réglages. |
| Micro et voix | Le niveau sonore utilise le micro. Le suivi français demande aussi la reconnaissance vocale et exige [le traitement sur appareil](https://developer.apple.com/documentation/speech/sfspeechrecognitionrequest/requiresondevicerecognition). Aucune sauvegarde de voix ni transcription dans les préférences. | Défilement à vitesse fixe. Aucun repli vers une transcription réseau. |
| Miroir | Bouton de démarrage, caméra AVFoundation, arrêt à la sortie du panneau. | Vérifier Caméra dans les réglages système. |
| Notifications | Autorisation sur activation dans Productivité. Le nom d’un minuteur peut apparaître dans les notifications. | L’encoche continue d’afficher les fins de minuteur. |
| Messages | Lecture sur clic de 25 textes individuels compatibles de la base locale en lecture seule. La base n’est pas une API stable et macOS peut exiger l’accès complet au disque. | Laisser la protection en place et ouvrir Messages. Le brouillon est proposé à Messages via une URL locale. Vérifier toujours destinataire et contenu. |
| Terminal et Raccourcis | Droits du compte utilisateur. Les commandes et raccourcis peuvent eux-mêmes modifier des fichiers ou communiquer par réseau. | Aucune exécution à l’ouverture du panneau. |

Les préférences standard stockent notamment les chemins, titres de playlists, notes, scripts et tâches, sans coffre chiffré supplémentaire. Les noms d’appareils, titres de musique et alertes peuvent être vus pendant un partage d’écran. Désactive les suivis concernés avant une présentation.

## Codex et Claude Code

Après installation définitive, sélectionne l’agent et copie le fragment affiché. Fusionne ses entrées dans le dictionnaire `hooks` existant de `~/.codex/hooks.json` ou `~/.claude/settings.json`. Conserve les hooks déjà présents et vérifie le chemin de la commande. Vérifie la confiance et les fonctions supportées par ta version dans [Codex](https://developers.openai.com/codex/hooks/) ou [Claude Code](https://code.claude.com/docs/en/hooks). Titt ne lit ni ne modifie ces fichiers.

Le hook PermissionRequest ouvre une fenêtre séparée. Le JSON de la demande peut contenir des données sensibles. Lis la commande complète. Autoriser exige un deuxième clic, Refuser rend une décision négative. « Dans l’outil », une entrée invalide ou une expiration à 45 secondes renvoient un objet vide. Les autres hooks et les politiques de l’agent restent applicables.

Le suivi facultatif ajoute SessionStart, UserPromptSubmit, PreToolUse, Stop et SessionEnd. Une notification distribuée locale contient le nom de l’agent, un identifiant abrégé haché et un état. Elle peut être observée ou imitée par une autre application locale. Elle ne sert jamais à autoriser une action. Les demandes simultanées peuvent se superposer. La fermeture d’une session retire son état. Aucun relevé de quota, aucun envoi à un service Titt.
