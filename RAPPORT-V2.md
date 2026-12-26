# Rapport LampControl 2.0

PR en brouillon : <https://github.com/hugoinformatique/LampControl/pull/14>
Branche : `feat/v2-maison`. Aucune fusion, aucun tag, aucune version publiée.

**Aucun test n'a été fait sur du matériel réel**, ni en lançant l'app complète sur un
Mac. Il n'y a ici ni Mac, ni ampoule, ni appareil Shelly ou Elgato.

## Ce qui est livré

- **Home Assistant** : adresse, jeton dans le Trousseau, choix des entités. Lumières,
  prises, climat, volets, aspirateurs, ventilateurs, scènes et scripts. État en direct
  par WebSocket, relecture périodique si le WebSocket ne passe pas, reconnexion
  automatique.
- **Appareils à côté des lampes** : filtre par type, commandes adaptées, mêmes styles
  que l'existant.
- **Shelly** Gen1 et Gen2+, **Elgato Key Light**, en HTTP local.
- **Automatisations** sur ces appareils, réservées à Premium.
- **Traductions** fr, en et es. README, guides, CHANGELOG à jour.
- **Étude Matter et HomeKit** : `docs/ROADMAP-2.0.md`. HomeKit est impossible hors App
  Store ; Matter est faisable mais demande un projet à part.

## Décisions prises

Tranchées par Hugo/Alexis le 26 décembre 2026.

1. **Seuil gratuit : 3 entités Home Assistant.** Gardé tel quel. Il se change à un seul
   endroit, `freeHomeAssistantEntities` dans `LicenseState.swift`.
2. **Shelly sans limite en gratuit.** Gardé tel quel : les prises et volets Shelly ne
   comptent nulle part, seuls les variateurs comptent comme des lampes.
3. **Elgato : gardé, avec l'avertissement** dans la documentation. Son API n'est pas
   publiée par Elgato, seulement par la communauté.
4. **Adresse de Home Assistant : sécurité d'abord.** Changer l'hôte, le port ou le
   schéma efface le jeton du Trousseau et le redemande. Le jeton est enregistré avec
   l'adresse pour laquelle il a été saisi, donc modifier le fichier de réglages à la
   main ne le détourne pas non plus. Deux conséquences :
   - une faute de frappe dans la nouvelle adresse coupe aussi l'ancienne connexion, et
     il faut ressaisir un jeton pour y revenir ;
   - une redirection vers une autre adresse, même de `http` vers `https` sur le même
     hôte, n'est plus suivie. L'app demande de saisir l'adresse finale.

TP-Link Kasa est écarté : les firmwares récents exigent l'email et le mot de passe du
compte TP-Link. Ces appareils passent par Home Assistant.

## Écart avec le brief

La PR vise `main` et non `feat/polar-licences` : la PR #13 a été fusionnée dans `main`
et la 1.4.0 publiée pendant la mission, sans intervention de ma part.

## Ce qui est vérifié

**Par la CI, sur macOS 26 :**

- Compilation en release et 41 tests : Home Assistant (lecture des entités, commandes,
  erreurs, WebSocket face à un faux serveur), Shelly, Elgato, offre gratuite,
  automatisations, traductions, rendu des écrans. Les données Home Assistant viennent
  d'une vraie instance 2026.12.3.
- Pour savoir si les tests servent à quelque chose, j'ai introduit 22 bugs volontaires
  sur une branche jetable, supprimée depuis : les 22 ont fait échouer le test prévu.
  Même contrôle pour la décision 4 : jeton non lié à l'adresse, jeton gardé pendant
  l'essai d'une nouvelle adresse, port ignoré. Les trois versions ont fait échouer
  `HomeAssistantTokenTests`.
- Les écrans sont dessinés par macOS et publiés en images (artefact `captures` de
  chaque run) : clair, sombre, trois langues, états vide et refusé. Les défauts vus
  dessus, par moi puis par un second relecteur, sont corrigés quand ils concernent la
  2.0.

**Hors CI, sur Linux :**

- Le code réseau de l'app contre une vraie instance Home Assistant 2026.12.3 avec ses
  appareils de démonstration : lecture, toutes les commandes, mauvais jeton, serveur
  arrêté, coupure réseau et reprise automatique. Le WebSocket passait par un petit
  relais, à cause d'une limite de Swift sur Linux.

**Relecture du code** par un agent indépendant : six points signalés. Quatre étaient de
vrais défauts, corrigés avec un test. Un ne s'est pas confirmé, test à l'appui. Le
dernier est la décision 4 ci-dessus, corrigé depuis.

Défauts qui existaient avant la 2.0 et que j'ai corrigés au passage :

- Après un redémarrage, les automatisations ne partaient plus tant qu'on n'en modifiait
  pas une.
- Une marque en panne masquait les appareils des autres.
- Un utilisateur équipé seulement en Nanoleaf ou WiZ n'avait pas de synchro automatique.
- Le HTTP vers une adresse IP, utilisé par Nanoleaf, est bloqué depuis macOS 14 selon la
  documentation d'Apple. `Info.plist` l'autorise maintenant sur le réseau local.

La CI a changé : compilation et tests tournent en parallèle, avec un délai maximum
(`scripts/run_tests.sh`).

## Ce qui n'est pas vérifié

- L'app complète lancée depuis `LampControl.app` : popover, clics, clavier, VoiceOver.
- L'écriture du jeton dans le vrai Trousseau et la demande d'accès au réseau local de
  macOS 15.
- La couleur des interrupteurs allumés : gris sur les captures, sans doute parce que la
  fenêtre de test n'est pas active. À confirmer sur ton Mac.
- Elgato et Shelly face à un vrai appareil : code écrit d'après la documentation, testé
  avec des réponses simulées.
- La batterie des aspirateurs sur une vraie instance : la démo de Home Assistant n'a pas
  ce capteur.
- Les sept marques existantes : leurs fournisseurs n'ont pas été modifiés, mais rien n'a
  été rejoué sur de vraies lampes.

Restes de l'ancienne interface, laissés tels quels : l'ambiance « Nuit » n'est pas
traduite, et son icône se voit mal en mode sombre.

## Essai conseillé avant publication

1. Installer la 2.0 par-dessus la 1.4.0 : lampes, scènes et licence toujours là.
2. Connecter ta vraie instance Home Assistant et couper le Wi-Fi une minute.
3. Relancer l'app : le jeton doit être retrouvé. Changer ensuite le port dans l'adresse :
   le jeton doit être redemandé.
4. En gratuit, choisir trois entités : les autres cases sont grisées et le bandeau mène
   à Premium.
