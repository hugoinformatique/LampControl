# Premium et licences

LampControl vend Premium (licence à vie, 5,99 €) via **Polar** (polar.sh), qui est
le vendeur officiel (Merchant of Record) : Polar encaisse, gère la TVA et envoie la
clé de licence à l'acheteur. Lemon Squeezy n'est plus utilisé (fermeture annoncée,
plus de transactions après le 31 mars 2027).

L'app appelle uniquement les endpoints publics `customer-portal` de Polar. Aucun
token Polar ne doit être ajouté dans l'app ni dans le dépôt.

## Gratuit et Premium

| | Gratuit | Premium |
| - | - | - |
| Lampes | 2 | Illimitées |
| Entités Home Assistant | 3 | Illimitées |
| Appareils Elgato et Shelly | Comme les lampes pour les Key Light et variateurs, sans limite pour le reste | Illimités |
| Automatisations, y compris les nouveaux appareils | Non | Oui |

Le seuil de 3 entités est une **proposition à valider avant la sortie de la 2.0**. Il
se change à un seul endroit : `LicenseEntitlements.freeHomeAssistantEntities` dans
`Sources/LampControl/Models/LicenseState.swift`. Les lampes venant de Home Assistant
comptent parmi ces 3 entités, pas parmi les 2 lampes.

## Configuration Polar

- Organisation `lampcontrol`
- Avantage « License Keys » : préfixe `LAMP`, 3 activations (3 Mac), le client peut
  libérer un Mac depuis son portail Polar
- Produit « LampControl Premium » : paiement unique, 5,99 EUR
- Lien de paiement public (checkout link)

## Configuration dans l'app (`Info.plist`)

| Clé | Rôle |
| - | - |
| `LCPolarAPIBase` | `https://api.polar.sh` en production, `https://sandbox-api.polar.sh` en test |
| `LCPolarOrganizationID` | UUID de l'organisation |
| `LCPolarBenefitID` | UUID de l'avantage License Keys |
| `LCLicenseCheckoutURL` | lien de paiement public |

Sandbox et production sont deux environnements séparés : les identifiants
changent tous au passage en production.

`Info.plist` pointe vers la production. Pour un build de test branché sur le
sandbox : `POLAR_ENV=sandbox scripts/build_app.sh` (achat avec la carte 4242).
Ne jamais publier ce build : Premium s'y débloque gratuitement.

## Parcours utilisateur

1. Réglages > Premium > « Acheter Premium » ouvre le paiement Polar.
2. Polar envoie la clé `LAMP-...` par email (elle est aussi dans le portail client).
3. L'utilisateur colle la clé dans Réglages > Premium. L'email d'achat est facultatif ;
   s'il est saisi, il doit correspondre à l'acheteur.
4. L'app active la clé sur ce Mac (`activate`), puis la valide contre l'avantage
   LampControl (`validate`). Elle stocke la clé et l'identifiant d'activation dans
   `~/Library/Application Support/LampControl/license.json`.
5. À chaque lancement, l'app revalide. Réponse 404 de Polar (clé inconnue,
   désactivée, révoquée) : retour en gratuit. Pas de réseau : l'état connu est conservé.
6. « Retirer » libère l'activation de ce Mac.

## Early Access

`LicenseState.earlyAccessEnabled = false` : la bêta gratuite est terminée, les
installations en Early Access passent en gratuit au lancement. Remettre `true`
rouvre une période où Premium est offert.

## Avant la mise en vente

- Tester en sandbox : achat avec la carte 4242 4242 4242 4242, activation,
  relance de l'app, retrait, réactivation, clé désactivée dans Polar.
- Créer l'organisation de production, passer la revue de compte Polar, remplacer
  les 4 valeurs de `Info.plist`, mettre à jour le lien de la landing page.
