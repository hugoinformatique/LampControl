# Matter, HomeKit et marques écartées : étude pour la suite

Étude de faisabilité rédigée le 26 décembre 2026. **Rien de ce document n'est
implémenté.** La version 2.0 couvre Home Assistant, Elgato Key Light et Shelly.

## En bref

| Piste | Faisable dans LampControl aujourd'hui ? | Recommandation |
| - | - | - |
| HomeKit | Non. Réservé au Mac App Store et à Mac Catalyst | Ne pas le faire. Passer par Home Assistant ou par l'app Raccourcis |
| Matter | Techniquement oui, à partir de macOS 13.3, avec un gros travail | Prototype limité, après la 2.0 et après l'obtention d'un compte Apple Developer |
| TP-Link Kasa et Tapo | Pas sans compte TP-Link | Passer par Home Assistant |

LampControl est aujourd'hui une app SwiftPM, native macOS, signée en ad hoc et
distribuée hors App Store avec Sparkle. C'est ce qui décide de presque tout.

## HomeKit

**Ce que dit Apple**

- Le framework HomeKit existe sur iOS, iPadOS, tvOS, watchOS, visionOS et Mac
  Catalyst 14+. macOS natif ne figure pas dans la liste
  ([HomeKit](https://developer.apple.com/documentation/homekit)).
- Il exige le droit `com.apple.developer.homekit`, ajouté par la capacité HomeKit de
  l'App ID
  ([Enabling HomeKit in your app](https://developer.apple.com/documentation/homekit/enabling-homekit-in-your-app)).
- Sur macOS, cette capacité est disponible pour l'App Store et **pas pour Developer
  ID**
  ([Supported capabilities, macOS](https://developer.apple.com/help/account/reference/supported-capabilities-macos/)).

**Conséquences**

Il faudrait une seconde app, en Mac Catalyst, vendue sur le Mac App Store. Elle ne
pourrait pas être livrée dans le DMG ni mise à jour par Sparkle, et l'App Store
impose ses propres règles de paiement, alors que Premium est vendu par Polar. Même un
compte Apple Developer payant ne lève pas ce blocage hors App Store.

**Ce qui marche sans HomeKit**

- Beaucoup d'accessoires HomeKit s'ajoutent à Home Assistant, donc à LampControl.
- À explorer : lancer depuis LampControl un raccourci créé par l'utilisateur dans
  l'app Raccourcis, qui sait agir sur l'app Maison. Peu de code, mais aucun retour
  d'état. Non testé.

## Matter

**Ce que dit Apple**

- Le framework Matter existe sur macOS 13.0+
  ([Matter](https://developer.apple.com/documentation/matter)), et la classe qui
  démarre un contrôleur, `MTRDeviceControllerFactory`, à partir de macOS 13.3
  ([référence](https://developer.apple.com/documentation/matter/mtrdevicecontrollerfactory)).
- Pour piloter un appareil, il faut l'intégrer à sa propre « fabric » : l'app gère
  alors ses certificats, une clé IPK à conserver dans le Trousseau et un stockage
  persistant
  ([Onboarding a Matter device](https://developer.apple.com/documentation/matter/onboarding-a-matter-device)).
- MatterSupport, qui affiche le parcours d'ajout du système, existe sur macOS 14+
  mais renvoie des erreurs aux apps Mac Catalyst
  ([MatterSupport](https://developer.apple.com/documentation/mattersupport)).
- Le droit `com.apple.developer.matter.allow-setup-payload`, qui permet à l'app de
  fournir elle-même le code d'appairage, est disponible avec Developer ID
  ([Supported capabilities, macOS](https://developer.apple.com/help/account/reference/supported-capabilities-macos/)).

**Contraintes pour LampControl**

- MatterSupport passe par une extension d'app. SwiftPM ne sait pas en produire : il
  faudrait un projet Xcode et une vraie signature.
- LampControl deviendrait un contrôleur Matter de plus. L'utilisateur devrait
  partager chaque appareil depuis son app actuelle, un par un.
- Les appareils Thread restent joignables seulement s'il y a un routeur de bordure
  Thread sur le réseau (HomePod mini, par exemple).
- Perdre les clés de la fabric oblige à tout appairer de nouveau. La sauvegarde et le
  changement de Mac doivent être prévus dès le départ.
- La CI n'a pas d'appareil Matter : il faut du matériel pour valider quoi que ce soit.

**Prototype proposé, si le sujet est retenu**

1. Compte Apple Developer et projet Xcode. La notarisation en profite aussi.
2. Ajouter une seule prise Wi-Fi avec son code de partage et la commander (cluster
   On/Off), sans interface.
3. Vérifier la reconnexion après redémarrage du Mac et changement d'adresse IP.
4. Décider ensuite. Le modèle `HomeDevice` et le protocole `HomeProvider` de la 2.0
   peuvent accueillir un fournisseur Matter sans toucher à l'interface.

À vérifier pendant le prototype, faute de source sûre : le comportement du framework
dans une app signée en ad hoc, et l'appairage d'un appareil neuf depuis un Mac sans
passer par MatterSupport.

En attendant, Home Assistant sait être contrôleur Matter et LampControl affiche déjà
ses appareils.

## TP-Link Kasa et Tapo

L'ancien protocole local (port 9999) est ouvert et simple, mais les firmwares récents
le ferment. Son remplaçant, KLAP, demande l'email et le mot de passe du compte
TP-Link pour ouvrir une session locale. Cela contredit l'objectif « sans cloud », et
le protocole n'est pas documenté par TP-Link : il a été reconstitué par la communauté.

Sources : python-kasa
[#1603](https://github.com/python-kasa/python-kasa/issues/1603),
[#1700](https://github.com/python-kasa/python-kasa/issues/1700),
[#1752](https://github.com/python-kasa/python-kasa/issues/1752) ;
openHAB [#22437](https://github.com/openhab/openhab-addons/issues/22437).

## Autres suites possibles

- Shelly protégés par mot de passe (authentification Digest documentée par Shelly).
- Découverte automatique des Elgato et Shelly par Bonjour, pour éviter la saisie
  d'adresse IP.
