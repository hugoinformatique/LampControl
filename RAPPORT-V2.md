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

## Décisions à prendre

1. **Seuil gratuit : 3 entités Home Assistant.** C'est ma proposition : assez pour
   essayer un climat, un volet et un aspirateur, pas pour équiper une maison. Il se
   change à un seul endroit, `freeHomeAssistantEntities` dans `LicenseState.swift`.
2. **Shelly sans limite en gratuit.** Les prises et volets Shelly ne comptent nulle
   part ; seuls les variateurs comptent comme des lampes. À garder ou à limiter ?
3. **Elgato : garder ou retirer ?** Ton brief demandait une API documentée et stable.
   Celle d'Elgato n'est pas publiée par Elgato, seulement par la communauté. Je l'ai
   gardée parce que tu la citais, avec un avertissement dans la documentation.
4. **Modifier l'adresse de Home Assistant garde l'ancien jeton** si le champ reste vide.
   C'est pratique pour passer du local au distant, mais une faute de frappe enverrait
   le jeton à un autre serveur. Alternative : redemander le jeton à chaque changement.

TP-Link Kasa est écarté : les firmwares récents exigent l'email et le mot de passe du
compte TP-Link. Ces appareils passent par Home Assistant.

## Écart avec le brief

La PR vise `main` et non `feat/polar-licences` : la PR #13 a été fusionnée dans `main`
et la 1.4.0 publiée pendant la mission, sans intervention de ma part.

## Ce qui est vérifié

@@VERIF@@

## Ce qui n'est pas vérifié

- L'app complète lancée depuis `LampControl.app` : popover, clics, clavier, VoiceOver.
- L'écriture du jeton dans le vrai Trousseau et la demande d'accès au réseau local de
  macOS 15.
- Elgato et Shelly face à un vrai appareil : code écrit d'après la documentation, testé
  avec des réponses simulées.
- La batterie des aspirateurs sur une vraie instance : la démo de Home Assistant n'a pas
  ce capteur.
- Les sept marques existantes : leurs fournisseurs n'ont pas été modifiés, mais rien n'a
  été rejoué sur de vraies lampes.

## Essai conseillé avant publication

1. Installer la 2.0 par-dessus la 1.4.0 : lampes, scènes et licence toujours là.
2. Connecter ta vraie instance Home Assistant et couper le Wi-Fi une minute.
3. Relancer l'app : le jeton doit être retrouvé.
4. En gratuit, cocher une quatrième entité : l'app doit proposer Premium.
