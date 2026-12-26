# LampControl

App de barre de menus macOS (Swift, SwiftUI, SwiftPM, macOS 13+) qui pilote lampes et
appareils de la maison. Seule dépendance : Sparkle.

## Commandes

- `swift build -c release` : compilation, faite aussi par la CI.
- `./scripts/run_tests.sh` : tests unitaires, une classe par processus (`swift test` marche aussi).
- `LC_SNAPSHOT_DIR=/tmp/captures swift test --filter SnapshotTests` : rendu des écrans
  en PNG. La CI les publie dans l'artefact `captures`.
- `./scripts/build_app.sh` : fabrique `dist/LampControl.app`.

Sans Mac, la vérification passe par la CI : pousser la branche, ouvrir une PR, puis
`gh run watch` et `gh run download -n captures`.

## Architecture (`Sources/LampControl/`)

- `Models/` : types purs. `LampDevice` pour les lumières, `HomeDevice` pour le reste.
- `Services/` : clients réseau, un fournisseur par marque (`LightProvider`, ou
  `HomeProvider` s'il gère plus que des lumières), automatisations, licence.
- `Store/` : fichiers JSON dans Application Support, secrets dans le Trousseau.
- `App/` : `AppState` (état unique, `@MainActor`) et vues. Styles dans
  `DesignSystem.swift`, à réutiliser.

Ajouter une marque : un cas dans `LightProviderKind`, un fournisseur, un store, une page
de réglages, les traductions, les tests et les deux guides `docs/CONFIGURATION*.md`.

## Règles

- Jetons et clés : `KeychainStore` uniquement, jamais dans un JSON ni un journal.
- Toute chaîne visible existe en fr, en et es. Un test compare clés et paramètres.
- Limites gratuit et Premium : uniquement dans `LicenseEntitlements`.
- `AppState(autostart: false)` dans les tests : ni disque, ni réseau.
- Documentation FR et EN modifiées ensemble, `CHANGELOG.md` à jour.
- Un tag publie une version (voir `docs/RELEASE.md`) : jamais sans accord explicite.
