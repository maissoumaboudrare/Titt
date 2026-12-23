# Titt 0.4.0 · Préversion Apple Silicon

- Deezer dispose de volets pour la file et les paroles, d’un import sélectif de playlists et de commandes conditionnelles. Le suivi WebKit réagit aux événements. Le ciblage Desktop via Accessibilité est facultatif.
- Le survol agrandit l’encoche, la lecture dispose de transitions et les widgets peuvent être déplacés et redimensionnés sur place.
- L’agenda présente un calendrier mensuel et des tâches datées locales.
- Le dépôt propose Poche, AirDrop et conversion par lot. Les liens vidéo directs HTTPS et la création d’extraits MP4 sont pris en charge.
- Ajout du panneau inférieur du presse-papiers, de raccourcis pour tous les panneaux et d’une boucle audio locale pour le Pomodoro.

Télécharge **Titt-0.4.0-arm64.zip** ou **Titt-0.4.0-arm64.dmg**, quitte Titt et ouvre **Installer.command**. La copie précédente est conservée. macOS 14 minimum, Liquid Glass à partir de macOS 26. La signature est locale, sans notarisation. Si Gatekeeper refuse le binaire, compile depuis les sources avec Xcode récent, sans changer les protections.

Tests effectués sur Mac arm64 avec 205 contrôles Swift, 69 vérifications JavaScript simulées, 29 contrôles WebKit sur page locale, un export vidéo, 43 rendus, un vrai pseudo-terminal et des contrôles graphiques d’installation et de restauration.

La lecture Deezer dépend du lecteur et des informations disponibles. Les tests de compte, de permissions et de matériel externe restent à réaliser. Le mixage par application est limité aux lecteurs pris en charge. La parité complète et la stabilité longue durée ne sont pas établies.

[Guide et installation](https://github.com/maissoumaboudrare/Titt/blob/v0.4.0/README.md) · [Matrice de parité](https://github.com/maissoumaboudrare/Titt/blob/v0.4.0/docs/PARITE.md) · [Validation](https://github.com/maissoumaboudrare/Titt/blob/v0.4.0/docs/TESTS.md)
