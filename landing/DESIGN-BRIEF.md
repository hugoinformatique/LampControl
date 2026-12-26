# Direction de design

## Brief

- **Cible** : une personne sur Mac qui a des lampes connectées de plusieurs marques et change d'app ou sort son téléphone pour les régler.
- **Promesse** : les lampes et la maison dans la barre de menu, deux lampes gratuitement.
- **Action** : télécharger. Achat de Premium en second.
- **Sources des textes** : README, `docs/`, `CHANGELOG.md`, ancienne page `landing/index.html` et code Swift de l'app. Une donnée absente du dépôt n'apparaît pas sur le site.

## Idée

Un mur de plâtre éclairé par des spots. Chaque lampe est un faisceau, la page s'allume et s'éteint comme une pièce. Aucune photo, aucune illustration : la lumière est le décor et la démonstration.

- **Accueil** : sept faisceaux pour sept marques. La fenêtre de l'app est jouable, ses interrupteurs et curseurs règlent les faisceaux. Les raccourcis ⌥0 à ⌥4 fonctionnent vraiment sur la page.
- **Pages de marque** : cinq faisceaux étalés sur la plage de blancs que l'app pilote pour cette marque, ou cinq couleurs quand elle dépend du modèle.
- **Roadmap** : un faisceau par sujet, allumé s'il est publié, en veille s'il est à l'étude. Même code sur l'accueil : trait ambré ou trait éteint.
- **Tarif** : deux lampes allumées sur sept, puis les sept.
- **Journée** : la courbe d'éclairage adaptatif de l'app, ouverte sur l'heure du visiteur.
- **Page introuvable** : le mur éteint.

## Règles

- Les couleurs des faisceaux sont calculées (température en kelvins, teinte et saturation) à partir des valeurs de l'app : `LightScenePreset.swift`, `CircadianTypes.swift` et bornes de chaque fournisseur. Voir `src/lib/light.ts`.
- Un seul accent, l'ambre `#ffc46b`, réservé à l'action principale.
- Mur gris minéral en clair, presque noir en sombre. Le thème suit le système, un bouton permet de le forcer.
- Jost pour les titres, Atkinson Hyperlegible Next pour le texte. Deux fichiers locaux réduits aux caractères utiles.
- Pas de texte au ras des lampes : le contraste y tombe sous 4,5:1 en sombre. Le fil d'Ariane est donc hors du mur.
- Mouvement : allumage au chargement et réponse directe aux réglages, rien au défilement. Tout s'arrête avec `prefers-reduced-motion`.
- Textes : phrase directe et factuelle en tête de page, pas de surtitre, pas de tiret long, pas de point final dans les titres, vouvoiement en français, tutoiement en espagnol.
