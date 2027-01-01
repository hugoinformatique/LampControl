# Site lampcontrol.app

Site vitrine de LampControl : Astro, sortie statique, français, anglais et espagnol. Il ne dépend pas de l'app et n'entre ni dans `Package.swift` ni dans le DMG.

## Commandes

Node 22.12 ou plus récent.

| Commande | Effet |
|---|---|
| `npm ci` | installe les dépendances |
| `npm run dev` | serveur de développement |
| `npm run check` | types et modèles Astro |
| `npm run build` | construit `dist/` |
| `npm test` | contrôle `dist/` : liens, `hreflang`, JSON-LD, sitemap, prix, version (à lancer après le build) |
| `npm run preview` | sert `dist/` en local |
| `npm run og` | refait les trois images de partage depuis la page d'accueil construite (Playwright requis, voir l'en-tête du script) |
| `npm run assets` | recalcule les textures de lumière (Python, numpy et Pillow) |

## Où modifier quoi

- **Textes** : `src/content/fr.ts`, `en.ts`, `es.ts`. Même structure dans les trois langues, contrôlée par `types.ts`. Les espaces insécables sont ajoutées au build.
- **Prix, liens d'achat et de téléchargement, version** : `src/lib/site.ts`.
- **Mentions légales** : `LEGAL` dans `src/lib/site.ts`, une seule fois pour les trois langues. Une valeur `null` s'affiche « À compléter ».
- **Roadmap** : `roadmap` dans les trois fichiers de textes. `done` pour ce qui est publié, `study` pour ce qui est à l'étude, sans date ni version future (`npm test` le contrôle).
- **Adresses des pages** : `src/lib/routes.ts`. Menu, `hreflang`, sitemap et `llms.txt` en découlent.
- **Couleurs, typographie, faisceaux** : `src/styles/global.css`. Principes dans [DESIGN-BRIEF.md](DESIGN-BRIEF.md).
- **Données structurées** : `src/lib/jsonld.ts`.
- **En-têtes, redirections, cache** : `public/.htaccess`.
- **Lecture par les agents IA** : voir ci-dessous.

## Lecture par les agents IA

| Adresse | Contenu | Source |
|---|---|---|
| `index.md` à côté de chaque page | la page en Markdown, tirée du HTML au build | `src/lib/markdown.ts` |
| `/llms.txt`, `/llms-full.txt` | résumé et version complète | `src/pages/` |
| `/facts.json` | version, offres, marques | `src/pages/facts.json.ts` |
| outils WebMCP | `get_pricing_and_download` et `check_brand_support`, en lecture seule | `src/lib/webmcp.client.ts` |

- `.htaccess` sert `index.md` à l'adresse de la page quand la requête demande `Accept: text/markdown`, et annonce cette version dans l'en-tête `Link`. `npm run dev` et `npm run preview` ne lisent pas ce fichier.
- WebMCP est en essai dans Chrome (`document.modelContext`). Sans cette API, le script ne fait rien. Chez les visiteurs, elle demande un jeton d'origin trial, absent du site à ce jour.
- `Content-Signal` dans `public/robots.txt` autorise la recherche, les réponses des IA et l'entraînement des modèles (choix de Hugo, janvier 2027).
- Pas de carte de serveur MCP (`/.well-known/mcp/server-card.json`) : LampControl n'a pas de serveur MCP.

## À chaque version de l'app

1. Mettre `VERSION` à jour dans `src/lib/site.ts`. `npm test` échoue tant qu'elle diffère de `Info.plist`.
2. Ajouter l'entrée en tête du changelog dans les trois fichiers de `src/content/`.
3. Relire les lignes qui citent une version, par exemple « Dans la version 2.0.1 » (accueil, tarif, support) : `grep -rn "2\.0\.1" src/content`.

## Mise en ligne

La procédure Hostinger est dans [RAPPORT.md](RAPPORT.md). Provenance des images et des polices : [ASSET-SOURCES.md](ASSET-SOURCES.md).
