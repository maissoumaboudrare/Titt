# Matrice fonctionnelle · Titt 0.5.0

Relevé du 17 décembre 2026. La [présentation française](https://getnotchnook.com/fr/) annonce 37 fonctions. Les [23 entrées du journal Pro 2.0](https://getnotchnook.com/changelog) regroupent plusieurs usages. Ce tableau les décompose et inclut les demandes complémentaires du projet. Le [journal Classic](https://getnotchnook.com/whats-new) sert aux régressions. Les fonctions propres à Windows, la facturation, les promotions et les autres produits ne font pas partie du périmètre.

Une ligne correspond à une capacité vérifiable. Les six états sont exclusifs. « Implémentée » signifie que le chemin utilisateur est codé. « Testée automatiquement » désigne seulement l’aspect nommé et son scénario. « Validée en conditions réelles » exige une exécution observée sur macOS avec les composants concernés. Un rendu hors écran ne certifie pas les clics. « Partielle » reste prioritaire si des fonctions manquent, même avec des tests. « Bloquée techniquement » indique un obstacle dans l’architecture publique et locale retenue. La somme des lignes ne mesure ni la qualité ni la fréquence d’usage.

| Domaine | Capacité | État | Preuve et limite |
| --- | --- | --- | --- |
| Encoche | Démarrage, placement en haut, ouverture et repli | Validée en conditions réelles | Contrôle de fenêtre AppKit sur Mac arm64, sans animation |
| Encoche | Largeur du bloc caméra et zone sûre | Implémentée | NSScreen et ses deux zones auxiliaires. Mesure physique à vérifier |
| Encoche | Géométrie sans découpe et coordonnées négatives | Testée automatiquement | Rectangles synthétiques, Tests/main.swift |
| Encoche | Survol, délais, clic et épingle | Implémentée | Aperçu élargi avant ouverture, délais, clic et épingle. Géométrie testée. |
| Encoche | Fermeture extérieure, saisie, Échap | Implémentée | Moniteurs locaux et globaux, garde sur les feuilles |
| Encoche | Dépôt depuis le Finder | Implémentée | URL de fichiers multiples |
| Encoche | Compact avec activité et musique | Implémentée | Rendu compact et priorités |
| Encoche | Écrans externes | Partielle | Poignées facultatives et panneau partagé, sans panneaux développés indépendants |
| Encoche | Spaces et plein écran | Implémentée | NSPanel auxiliaire, essai en plein écran requis |
| Encoche | Filtrage par activité en plein écran | Absente | Pas de filtre par application |
| Encoche | Balayage sur le bandeau | Partielle | Glisser vertical et horizontal, pas tous les gestes du pavé tactile |
| Encoche | Endurance du modèle | Testée automatiquement | 100 cycles sans fenêtre physique |
| Interface | Noir avec raccords concaves | Implémentée | NotchShape, coins bas variables |
| Interface | Liquid Glass et réduction de transparence | Implémentée | Effet natif dès macOS 26, matériau avant |
| Interface | Ressort, flou et sélection animée | Partielle | Paramètres originaux, fidélité temporelle et fréquence non mesurées |
| Interface | Réduire les animations | Implémentée | Environnement SwiftUI et NSWorkspace |
| Interface | Navigation flottante et accès aux panneaux | Implémentée | Barre à libellé actif et menu secondaire |
| Interface | Ordre, ajout et retrait des widgets | Implémentée | Éditeur dans l’encoche avec sélecteurs et déplacement par poignée, quatre emplacements. |
| Interface | Taille des widgets et du panneau | Partielle | Largeurs relatives mémorisées, hauteur globale. Pas de grille à plusieurs rangées. |
| Interface | Écrans en français | Testée automatiquement | 13 rendus, tailles réduites et 16 catégories. Pas de traduction multilingue |
| Interface | CPU et charge du Mac | Implémentée | Échantillons Mach et IOKit, aucune courbe synthétique |
| Interface | Calcul des largeurs et déplacement des colonnes | Testée automatiquement | Tests/main.swift, conservation des dimensions et bornes |
| Musique | Signaux du lecteur intégré | Testée automatiquement | WebKit local, isolation, regroupement des événements et pause simulée |
| Musique | Ciblage de Deezer Web | Partielle | Chrome et Safari, lecture active unique ou reprise sur signature unique après pause. Scripts compilés, session à tester. |
| Musique | Lecture intégrée | Partielle | WKWebView dédié, cookies, DRM et connexion externes dépendants de Deezer |
| Musique | Deezer Desktop | Partielle | Option Accessibilité pour cibler les boutons et métadonnées. Analyse simulée, aucune session Desktop testée. |
| Musique | Titre, artiste, album et illustration Web | Partielle | Media Session ou éléments visibles, dépend de la page |
| Musique | Validation des origines et pochettes | Testée automatiquement | Origines trompeuses, mauvais schéma et URL non autorisée |
| Musique | Lecture, pause, précédent et suivant ciblés | Partielle | Commandes simulées, disponibles selon l’onglet |
| Musique | Position, durée, temps restant, recherche | Partielle | Média ou curseur HTML reconnu, barre interactive, temps interpolé brièvement, revalidation de la piste. |
| Musique | Volume du lecteur | Partielle | Média HTML accessible ou AppleScript |
| Musique | Favoris | Partielle | Bouton identifiable et morceau inchangé exigés |
| Musique | File et morceau suivant | Partielle | Jusqu’à 24 lignes exposées, sélection si bouton et identifiant cohérents. Test sur page locale. |
| Musique | Paroles synchronisées | Partielle | Volet à trois lignes, signal WebKit déclenché par le site. Import LRC local synchronisé si la position est fournie. Pas de catalogue externe. |
| Musique | Playlists Deezer | Partielle | Import sélectif, recherche, liens locaux, lancement si le bouton de la liste ouverte est identifiable. |
| Musique | Validation des liens de playlists | Testée automatiquement | Déduplication et suppression des paramètres, cas hostiles |
| Musique | Bibliothèque Deezer complète et synchronisée | Bloquée techniquement | Autorisation OAuth et accès développeur non disponibles pour ce projet |
| Musique | Musique et Spotify | Partielle | Métadonnées et contrôles AppleScript. Pas de pochette ni file native |
| Musique | Sélection dynamique de la source | Partielle | Choix manuel persistant et surveillance des lancements |
| Musique | Autres lecteurs | Partielle | Touches globales, sans identification garantie |
| Musique | Métadonnées universelles En cours de lecture | Bloquée techniquement | Aucune API publique générale identifiée pour le contenu des autres applications |
| Musique | Lecture aléatoire et répétition | Partielle | Commandes conditionnelles pour Deezer, Musique et Spotify. Tests WebKit locaux. |
| Audio | Choix de la sortie et mise à jour | Implémentée | Core Audio avec événements des périphériques |
| Audio | Volume de la sortie | Partielle | Si le périphérique accepte le volume principal virtuel |
| Audio | Volumes par application | Partielle | Musique et Spotify séparément, volume Web si exposé. Pas de mixeur universel |
| Audio | Niveau de sortie en direct | Implémentée | Tap Core Audio privé à la demande, macOS 14.2 minimum. Autorisation réelle à tester |
| Audio | Mesure crête et remise à zéro | Testée automatiquement | Tests/Meter.c sur PCM artificiel, NaN, infini et données vides |
| Audio | Remplacement des indicateurs de volume et luminosité | Absente | Indicateurs système conservés |
| Activités | Détection Bluetooth et AirPods | Partielle | Appareils appairés, nom et état de connexion selon IOBluetooth |
| Activités | Écouteurs gauche, droit et boîtier | Partielle | Relevé manuel via system_profiler si ces champs existent |
| Activités | Niveaux absents ou aberrants | Testée automatiquement | Cas synthétiques, y compris zéro et champ absent |
| Activités | Charge, secteur, batterie faible et pleine | Implémentée | IOPS et notification de source d’alimentation |
| Activités | Seuils et transitions de batterie | Testée automatiquement | Capacité, branchement, charge complète, seuil bas |
| Activités | Téléchargements et progression | Partielle | Événements de dossier, fichiers partiels et tailles si mesurables, sans total |
| Activités | Arbitrage simultané | Testée automatiquement | File bornée, priorité, déduplication et ordre |
| Activités | Alerte brève et disparition | Implémentée | Quatre secondes par avis, mode discret |
| Agenda | Comptes macOS, iCloud, Google et Exchange | Implémentée | EventKit via les comptes configurés dans Calendrier |
| Agenda | Jour, sept jours, précédent et suivant | Implémentée | Plages locales glissantes, retour à aujourd’hui |
| Agenda | Chevauchement, minuit et heure d’été | Testée automatiquement | Journée de 23 h et événements nocturnes |
| Agenda | Filtres de calendriers | Implémentée | Exclusions persistées par identifiant |
| Agenda | Création, modification et suppression | Partielle | Événements simples uniquement, suppression confirmée |
| Agenda | Prochain rendez-vous et décompte | Implémentée | Décompte sous une heure, alerte dans les cinq minutes |
| Agenda | Détection de liens de réunion | Testée automatiquement | Zoom, Teams, Meet, FaceTime et hôtes frauduleux |
| Agenda | Vue mensuelle et tâches datées | Implémentée | Grille du mois, sélection de date, tâches locales, report au lendemain. Fonctionne sans accès EventKit pour les tâches. |
| Agenda | Calcul du mois et persistance des tâches | Testée automatiquement | 42 jours, changement d’heure et sérialisation |
| Fichiers | Export d’un extrait local | Testée automatiquement | Vidéo générée de deux secondes, extrait MP4 relu et fichier invalide rejeté |
| Fichiers | Bac de session et poche persistante | Implémentée | Références locales, sans copie automatique |
| Fichiers | Entrées multiples, sortie et collage | Implémentée | NSItemProvider, Finder et presse-papiers |
| Fichiers | Poches multiples par secousse | Absente | Une poche et une liste de session |
| Fichiers | Déplacement par Option et piles | Absente | Les originaux ne sont pas déplacés |
| Fichiers | Favoris et références disparues | Implémentée | Étoile, état Introuvable et retrait sans suppression |
| Fichiers | Quick Look, partage et AirDrop | Implémentée | Services natifs, essai avec destinataire requis |
| Fichiers | Dépôt direct vers AirDrop et conversion | Implémentée | Trois zones, choix du format et conversion séquentielle. Envoi AirDrop à confirmer sur Mac. |
| Fichiers | JPEG, PDF image, texte et ZIP | Testée automatiquement | sips, textutil et ditto sur fichiers de contrôle |
| Fichiers | PNG et MP4 | Partielle | sips et avconvert selon les formats, MP4 non validé |
| Fichiers | Téléchargement et découpe de vidéo par lien | Partielle | Liens directs HTTPS MP4, MOV et M4V, progression si connue, annulation et découpage local. Pas de sites de streaming. |
| Fichiers | Historique du presse-papiers | Partielle | Textes en mémoire, recherche, filtres, tri et favoris de session dans le panneau inférieur. Pas de collections personnalisées. |
| Fichiers | Exclusion des contenus marqués sensibles | Testée automatiquement | Types de presse-papiers, sans garantie sur les secrets en texte ordinaire |
| Productivité | Notes et fenêtre étendue | Implémentée | Brouillon local partagé avec le widget |
| Productivité | Notes enrichies multiples | Implémentée | Notes locales multiples, recherche, aperçu Markdown en ligne, suppression confirmée. Pas de traitement de texte WYSIWYG. |
| Productivité | Tâches, priorité, achèvement et restauration | Partielle | Liste et historique de Focus, tâches datées dans Agenda. Listes séparées. |
| Productivité | Compte à rebours et reprise | Testée automatiquement | Échéance, pause, réveil, sérialisation |
| Productivité | Pomodoro réglable | Testée automatiquement | Travail, pauses, cycles et migration 0.2 |
| Productivité | Minuteurs simultanés | Implémentée | Échéances nommées persistantes |
| Productivité | Graduation du minuteur et haptique | Implémentée | Glisser à l’arrêt dans le widget |
| Productivité | Musique de concentration automatique | Implémentée | Fichier audio choisi par l’utilisateur, en boucle pendant les phases de travail du Pomodoro. Écoute à vérifier. |
| Productivité | Chronomètre et tours | Testée automatiquement | Durée, reprise et décimales |
| Productivité | Notifications natives | Partielle | Fins de minuteur quand Titt fonctionne, après autorisation |
| Productivité | Prompteur, vitesse et scripts | Implémentée | Défilement et bibliothèque locale |
| Productivité | Suivi de la voix | Partielle | Niveau sonore ou alignement de mots en français si le modèle local est disponible. Position verticale estimée |
| Productivité | Caméra miroir | Implémentée | Session AVFoundation à la demande |
| Productivité | Terminal zsh interactif | Validée en conditions réelles | Vrai pseudo-terminal, état, répertoire, saisie, Ctrl+C, fermeture et relance |
| Productivité | Terminal plein écran et historique | Partielle | Historique de session et texte, pas d’émulation VT complète |
| Productivité | Lancement de Raccourcis Apple | Implémentée | Par nom et action explicite |
| Productivité | Météo | Absente | Pas de service météo interrogé |
| Messages | Lecture locale à la demande | Partielle | Textes iMessage individuels compatibles, protection macOS |
| Messages | Filtrage des textes | Testée automatiquement | Base SQLite fictive, SMS et groupe écartés |
| Messages | Réponse rapide | Partielle | Brouillon vers Messages, confirmation dans cette application |
| Messages | Notifications entrantes, groupes et pièces jointes | Absente | Pas d’observation en arrière-plan |
| Agents | Hooks Claude Code et Codex | Partielle | Configuration à fusionner manuellement, versions des clients à vérifier |
| Agents | Contexte, refus et double confirmation | Implémentée | Panneau séparé, délégation après expiration |
| Agents | Format des décisions | Testée automatiquement | Autoriser, refuser et absence de décision |
| Agents | Suivi des sessions et fin de tâche | Partielle | États locaux facultatifs, pas de journal détaillé ni de réponses aux questions |
| Agents | Quotas et dates de renouvellement | Absente | Pas de lecture des identifiants des clients |
| Réglages | Fenêtre native redimensionnable | Implémentée | Seize catégories avec navigation |
| Réglages | Raccourcis globaux | Partielle | Bascule, 13 panneaux et presse-papiers. Combinaisons fixes. |
| Réglages | Connexion, permissions et diagnostic | Implémentée | SMAppService, statuts et liens vers Réglages système |
| Réglages | Réinitialisation visuelle | Implémentée | Confirmation, conserve les contenus |
| Livraison | Mise à jour manuelle et sauvegarde | Validée en conditions réelles | Installation locale isolée avec vrai contrôle graphique |
| Livraison | Restauration et refus d’une copie altérée | Validée en conditions réelles | Échec injecté, comparaison binaire après remise en place |
| Livraison | Mise à jour automatique | Absente | Consultation volontaire des versions |
| Livraison | Usage quotidien prolongé | Partielle | Pas de mesure longue durée de batterie, mémoire ou stabilité |

## Observations et décisions

La [démo interactive](https://getnotchnook.com/fr/) et ses vidéos montrent la pochette à gauche du bloc caméra, les états courts, une barre flottante, un accueil plus large que le lecteur et un flou transitoire. La silhouette, les quatre colonnes et l’animation sont redessinées dans Titt. Les dimensions et les durées sont des estimations. Les guides [musique](https://getnotchnook.com/guides/notchnook-music-controls), [productivité](https://getnotchnook.com/guides/notchnook-calendar-notes-timers) et [fichiers](https://getnotchnook.com/guides) complètent les parcours. Aucun fichier propriétaire n’est distribué.

Le [retour d’utilisateurs sur la batterie](https://www.reddit.com/r/macapps/comments/1hb8cna/how_is_notchnook_on_battery/) est anecdotique. Les correctifs Classic sur la mémoire, les minuteurs et la saisie ont motivé les contrôles de fermeture, de reprise et de focus. Aucun chiffre d’autonomie comparatif n’en est déduit.
