# Validation de la préversion 0.4.1

Essais du 17 décembre 2026 sur un environnement macOS 27 arm64 avec Swift 6.4.4 et le SDK macOS 27.3. Le déploiement minimal compilé est macOS 14. Aucune campagne sur les anciennes versions du système.

| Commande | Résultat observé | Portée |
| --- | --- | --- |
| `bash test.sh` | 210 vérifications Swift, 72 assertions JavaScript avec Node, 7 étapes de dialogue PTY et mesure PCM C réussies | Minuteurs, agenda, état, URL, niveaux manquants, géométrie, hooks, alignement des mots, faux DOM, vrai zsh et audio artificiel |
| `bash render.sh` | 43 images produites, base Messages et commande shell vérifiées | 13 panneaux, 16 sections de réglages, 5 tailles minimales, encoche compacte, cinq variantes musicales, dépôt, widgets et presse-papiers |
| `bash render.sh` | 100 cycles du modèle, 10 000 passages sans minuteur, JPEG, PDF, TXT et ZIP réussis | Le chronométrage concerne uniquement Model.advance, pas la consommation de l’application |
| `bash Tests/webkit.sh` | 29 contrôles WebKit | HTML local fictif, commandes, file, paroles, curseurs, événements et isolation. Aucun compte utilisé |
| `bash Tests/video.sh` | MOV de deux secondes exporté et relu en MP4 d’une seconde | Encodeur macOS sur une vidéo synthétique, aucun serveur distant |
| `bash build.sh` | Binaire Mach-O arm64 optimisé, validation stricte de la signature ad hoc | Pas de notarisation ni d’authentification de l’éditeur |
| `build/Titt.app/Contents/MacOS/Titt --verify-launch` | Démarrage, extrémité supérieure de l’écran, largeur ouverte et repli contrôlés avec WindowServer | Les animations sont coupées dans cette commande |
| `bash Tests/install.sh` | Installation, mise à jour, échec de démarrage injecté, restauration comparée octet par octet et rejet d’une copie altérée | Dossier de test unique sous build. Deux installations successives du même binaire. Aucun remplacement dans Applications |

Les scripts AppleScript produits pour Safari, Chrome et Musique ont été compilés avec osacompile sans les lancer contre un compte. Les rendus des panneaux ont été inspectés hors écran. Les autorisations refusées sont prises en compte dans le code. Les données manquantes et l’indisponibilité des sources sont en partie simulées. Les réglages TCC du Mac n’ont pas été modifiés pour les tests. Les messages LaunchServices éventuels du rendu sans session ne prouvent pas que les notifications interprocessus fonctionnent.

## À reproduire

1. Utiliser Xcode récent et Node pour la partie JavaScript. Lancer les commandes du README à la racine. Le test PTY attend de vrais retours de zsh. Un environnement sans WindowServer ne peut pas valider l’installateur.
2. Examiner les PNG dans build en local. Ils ne font pas partie des paquets publics. Vérifier la lisibilité à petite largeur et avec la réduction de transparence.
3. Vérifier l’archive téléchargée avec `shasum -a 256 Titt-0.4.1-arm64.zip` et comparer au fichier SHA256SUMS de la même version. Pour l’image disque, utiliser `hdiutil verify Titt-0.4.1-arm64.dmg`.

## Validation manuelle restante

- Tester la lecture Deezer avec un compte réel, une playlist, un changement de titre, un refus d’automatisation et une perte réseau. Refaire le test avec deux onglets puis en fermer un.
- Contrôler le premier clic et la frappe, les gestes, l’épinglage, la fermeture, les Spaces, le plein écran, la veille, le retrait et le retour d’un écran externe.
- Créer puis modifier et supprimer un événement de test sans invités. Tester un calendrier en lecture seule et une réunion.
- Vérifier AirDrop avec un fichier neutre, Quick Look, MP4, le volume, la sortie, le niveau audio et les AirPods. Comparer les charges au système.
- Vérifier séparément la caméra, le micro, les mots en français et un minuteur après veille. Pour les hooks, tester d’abord le refus et l’expiration avec une commande sans effet.
- Observer CPU, mémoire et énergie dans Moniteur d’activité sur plusieurs heures avec les suivis activés puis désactivés. Aucune conclusion chiffrée de consommation au repos ni de stabilité prolongée à ce stade.
