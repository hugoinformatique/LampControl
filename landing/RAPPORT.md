# Rapport : site lampcontrol.app

Fait le 26 décembre 2026 sur la branche `feat/landing-astro`. Rien n'est fusionné ni déployé.
PR en brouillon : https://github.com/hugoinformatique/LampControl/pull/15

## À traiter en premier

1. **La page en ligne vend encore par Lemon Squeezy.** `https://lampcontrol.app` date du 14 mai 2026 et ses quatre boutons d'achat ouvrent un panier Lemon Squeezy qui répond toujours. L'app 1.4.0 n'active que des licences Polar (`LicenseActivationService.swift`). D'après ce code, un achat fait aujourd'hui sur cette page donnerait une clé que l'app refuse. Mettre ce site en ligne règle le problème ; en attendant, désactiver le produit côté Lemon Squeezy.
2. **L'éclairage adaptatif, fonction payante, est faux sur Hue, LIFX et Tuya dans la 1.4.0.** `AppState.swift`, `applyCircadianNow` (vers la ligne 1229) envoie des pourcentages et des kelvins à toutes les marques, alors que ces trois-là attendent d'autres unités.
3. **Nanoleaf et WiZ ne se synchronisent pas s'ils sont les seules marques configurées.** `AppState.swift:264`, `canSync` les oublie : la liste reste vide.

Les points 2 et 3 viennent d'une lecture du code, sans essai sur de vraies lampes. Je n'ai pas touché à l'app, hors périmètre. Le site le dit franchement avec des phrases bornées à « Jusqu'à la version 1.4.0 » (accueil, tarif, Nanoleaf, WiZ, support). Une fois l'app corrigée, il faudra les retirer : `grep -rn "1\.4\.0" src/content`.

## Pages

42 pages, soit 14 par langue, plus une page introuvable commune.

| Page | Français | Anglais | Espagnol |
|---|---|---|---|
| Accueil | `/` | `/en/` | `/es/` |
| Marques (7) | `/controler-…-mac/` | `/en/control-…-mac/` | `/es/controlar-…-mac/` |
| Tarif | `/tarif/` | `/en/pricing/` | `/es/precio/` |
| FAQ | `/faq/` | `/en/faq/` | `/es/preguntas-frecuentes/` |
| Support | `/support/` | `/en/support/` | `/es/soporte/` |
| Nouveautés | `/changelog/` | `/en/changelog/` | `/es/changelog/` |
| Bientôt | `/bientot/` | `/en/coming-soon/` | `/es/proximamente/` |
| Confidentialité | `/confidentialite/` | `/en/privacy/` | `/es/privacidad/` |

Marques : Philips Hue, LIFX, Nanoleaf, Govee, WiZ, Yeelight, Tuya / Smart Life.

Pour les moteurs : `sitemap-index.xml`, `robots.txt`, `llms.txt`, `llms-full.txt`, canoniques, `hreflang` avec l'anglais par défaut, une image de partage PNG par langue, JSON-LD `SoftwareApplication` (0 € et 5,99 €), `FAQPage`, `BreadcrumbList` et `Organization`. Aucune note ni avis.

## Scores Lighthouse

Lighthouse 13.9.1, Chromium sans interface, site construit servi en local avec gzip et les règles de cache du `.htaccess`. Ce ne sont pas des mesures en ligne : l'hébergement ajoutera sa latence.

**Accessibilité, SEO, bonnes pratiques** : 100 / 100 / 100 sur chacune des 42 pages (profil mobile).

**Performance**, trois passages par page et par profil :

| Page | Mobile (min à max) | Desktop (min à max) | LCP mobile | LCP desktop | CLS max | Poids |
|---|---|---|---|---|---|---|
| `/` | 100 (100 à 100) | 100 (100 à 100) | 0,66 s | 0,29 s | 0,001 | 89 Ko |
| `/en/` | 100 (100 à 100) | 100 (100 à 100) | 0,63 s | 0,30 s | 0,001 | 88 Ko |
| `/controler-philips-hue-mac/` | 100 (100 à 100) | 100 (100 à 100) | 1,13 s | 0,28 s | 0 | 84 Ko |
| `/tarif/` | 100 (100 à 100) | 100 (100 à 100) | 1,05 s | 0,26 s | 0 | 83 Ko |
| `/faq/` | 100 (100 à 100) | 100 (100 à 100) | 1,13 s | 0,28 s | 0 | 84 Ko |

TBT médian de 0 à 62 ms en mobile.

## Contrôles faits

- `npm run check`, `npm run build`, `npm test` et `devcheck` passent. Les 14 tests ont été éprouvés : chacun échoue quand on casse ce qu'il protège.
- Contraste mesuré sur les pixels réellement peints derrière chaque texte : 8 pages, clair et sombre, 390 et 1440 px. Aucun texte sous 4,5:1 (3:1 pour les grands titres), les 5 % de pixels les moins favorables de chaque ligne étant écartés.
- Clavier : ordre, focus visible, lien d'évitement, menu mobile (Échap, clic dehors), curseurs, raccourcis ⌥0 à ⌥4.
- `prefers-reduced-motion` : aucune animation. Sans JavaScript : contenu et liens présents.
- Aucun débordement horizontal de 320 à 1920 px sur 7 pages.
- Captures relues par un second regard distinct, corrections appliquées.

## Captures

| Accueil, sombre | Accueil, clair |
|---|---|
| ![Accueil en sombre](docs/captures/accueil-sombre.webp) | ![Accueil en clair](docs/captures/accueil-clair.webp) |

| Philips Hue | Tarif |
|---|---|
| ![Page Philips Hue](docs/captures/hue-sombre.webp) | ![Page tarif](docs/captures/tarif-clair.webp) |

| Mobile, sombre | Mobile, clair |
|---|---|
| ![Accueil mobile en sombre](docs/captures/mobile-sombre.webp) | ![Page Govee mobile en clair](docs/captures/mobile-clair.webp) |

## Mise en ligne sur Hostinger

Le domaine pointe déjà vers 82.25.113.188 et le certificat couvre `lampcontrol.app` et `www` (valable jusqu'au 28 janvier 2027, à renouveler automatiquement par hPanel).

1. `cd landing && npm ci && npm run build && npm test`
2. Dans hPanel, Gestionnaire de fichiers, télécharger une copie de `public_html` : c'est le retour arrière.
3. Vider `public_html` de l'ancien site (`index.html`, `en/`, `es/`, `styles.css`, `script.js`, `og-image.svg`, `robots.txt`, `sitemap.xml`). L'ancien `sitemap.xml` doit disparaître, sinon la redirection vers le nouveau ne joue pas.
4. S'il existe déjà un `.htaccess`, en garder les lignes ajoutées par Hostinger et les placer au-dessus des nôtres.
5. Envoyer le **contenu** de `dist/`, y compris le fichier caché `.htaccess`.
6. Vider le cache Hostinger (hPanel, Performance) puis vérifier :
   - `curl -I https://www.lampcontrol.app/tarif/` renvoie une 301 vers le domaine sans `www` ;
   - `curl -I https://lampcontrol.app/nimporte` renvoie une 404 ;
   - `curl -I https://lampcontrol.app/sitemap.xml` renvoie une 301 vers `sitemap-index.xml` ;
   - un achat et un téléchargement depuis le site.
7. Google Search Console et Bing Webmaster Tools : déclarer `https://lampcontrol.app/sitemap-index.xml`.
8. Passer l'accueil et une page de marque au test des résultats enrichis de Google.

## Il manque

- **Mentions légales.** Un site professionnel français doit en avoir. Il faut l'identité de l'éditeur (forme juridique, adresse, SIRET, directeur de publication), absente du dépôt. Je n'ai rien inventé.
- **La boîte `support@lampcontrol.app`.** Le domaine a bien des serveurs mail Hostinger, mais je n'ai pas vérifié que l'adresse existe. Tout le support du site y mène.
- **La base de la PR.** La PR #13 a été fusionnée dans `main` pendant ce travail. Celle-ci vise `feat/polar-licences` comme demandé, dont le contenu est identique à `main`. Changer la base pour `main` avant de fusionner.

## Limites

- Non testé : Safari et Firefox, vrais téléphones, VoiceOver, `.htaccess` sur un vrai serveur LiteSpeed.
- Les modes de concentration macOS n'apparaissent pas sur le site : le code de l'app ne les détecte pas encore.
- `npm audit` signale 5 alertes dans les dépendances d'Astro. Elles ne concernent que la construction, rien n'est envoyé aux visiteurs. Le correctif proposé ferait revenir à Astro 5 : non appliqué.
- Hors périmètre mais à reprendre : les README de l'app citent encore Lemon Squeezy et l'ancien prix.
