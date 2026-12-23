# Titt 0.4.1 · Préversion Apple Silicon

Reprise de Deezer après une pause avec plusieurs onglets si la piste est identifiable sans ambiguïté. Barre de progression élargie au survol, déplacement par clic ou glissement et réglage VoiceOver par pas de cinq secondes. Transition de pochette.

Télécharge **Titt-0.4.1-arm64.zip** ou **Titt-0.4.1-arm64.dmg**, quitte Titt et ouvre **Installer.command**. La copie précédente est conservée. macOS 14 minimum, Liquid Glass à partir de macOS 26. La signature est locale, sans notarisation. Si Gatekeeper refuse le binaire, compile depuis les sources avec Xcode récent, sans changer les protections.

Tests effectués sur Mac arm64 avec 210 contrôles Swift, 72 vérifications JavaScript simulées, 29 contrôles WebKit sur page locale, un export vidéo, 43 rendus, un vrai pseudo-terminal et des contrôles graphiques d’installation et de restauration.

La lecture Deezer dépend du lecteur et des informations disponibles. Les tests de compte, de permissions et de matériel externe restent à réaliser. Le mixage par application est limité aux lecteurs pris en charge. La parité complète et la stabilité longue durée ne sont pas établies.

[Guide et installation](https://github.com/maissoumaboudrare/Titt/blob/v0.4.1/README.md) · [Matrice de parité](https://github.com/maissoumaboudrare/Titt/blob/v0.4.1/docs/PARITE.md) · [Validation](https://github.com/maissoumaboudrare/Titt/blob/v0.4.1/docs/TESTS.md)
