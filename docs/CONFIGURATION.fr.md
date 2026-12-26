# Guide de configuration

> 🇬🇧 [Read this guide in English](CONFIGURATION.md)

LampControl gère neuf marques et Home Assistant en parallèle. Vous pouvez en activer
un seul ou tous : les appareils apparaissent dans une seule liste.

| Marque | Type d'accès | Internet requis ? |
| --- | --- | --- |
| **Tuya / Smart Life** | Cloud (Access ID + Secret + UID) | Oui |
| **Philips Hue** | Bridge local (LAN) | Non (LAN) |
| **LIFX** | Cloud (token personnel) | Oui |
| **Govee** | Cloud (clé API Developer) | Oui |
| **Yeelight** | LAN direct (mode développeur) | Non (LAN) |
| **Nanoleaf** | LAN local (appairage) | Non (LAN) |
| **WiZ** | LAN direct (UDP) | Non (LAN) |
| **Elgato Key Light** (2.0) | LAN direct (HTTP) | Non (LAN) |
| **Shelly** (2.0) | LAN direct (HTTP) | Non (LAN) |
| **Home Assistant** (2.0) | Votre instance (jeton d'accès) | Seulement si elle est distante |

Chaque marque a sa propre section de réglages dans **Réglages → Fournisseurs**.
Sautez directement à la section correspondante :

- [Tuya](#tuya--smart-life)
- [Philips Hue](#philips-hue)
- [LIFX](#lifx)
- [Govee](#govee)
- [Yeelight](#yeelight)
- [Nanoleaf](#nanoleaf)
- [WiZ](#wiz)
- [Elgato Key Light](#elgato-key-light)
- [Shelly](#shelly)
- [Home Assistant](#home-assistant)

---

## Tuya / Smart Life

LampControl a besoin de quatre informations pour communiquer avec le cloud
Tuya :

1. Un **Access ID**
2. Un **Access Secret**
3. La **région** de votre compte (Europe, US West, US East, Chine, Inde, …)
4. L'**UID** du compte Tuya / Smart Life qui possède vos lampes

Ce guide vous explique comment obtenir les quatre. Comptez environ cinq
minutes la première fois — c'est à faire une seule fois.

> Tuya renomme parfois certaines sections de son portail. Si un libellé a
> changé, cherchez l'équivalent le plus proche — la procédure de fond est
> stable.

---

## 1. Appairer vos lampes dans l'application mobile

Avant que LampControl puisse parler à vos lampes, elles doivent être
appairées dans l'écosystème Tuya.

- Installez **Smart Life** ([iOS](https://apps.apple.com/app/smart-life-smart-living/id1115101477) /
  [Android](https://play.google.com/store/apps/details?id=com.tuya.smartlife))
  ou n'importe quelle app Tuya livrée avec vos lampes.
- Créez un compte avec une **adresse email** (pas un numéro de téléphone —
  ça rend le lien cloud plus simple plus tard).
- Appairez vos lampes en suivant les instructions du fabricant. Confirmez
  qu'elles répondent depuis l'app mobile.

Notez :

- L'email/téléphone utilisé.
- Le **pays** choisi à l'inscription. C'est votre **région**.

---

## 2. Créer un projet Tuya IoT Cloud

1. Allez sur <https://iot.tuya.com/> et **connectez-vous** (ou créez un
   compte).
2. Dans la barre latérale gauche, choisissez **Cloud → Development**.
3. Cliquez sur **Create Cloud Project**.
4. Remplissez :
   - **Project name** : ce que vous voulez (ex. `LampControl`).
   - **Industry** : *Smart Home*.
   - **Development Method** : *Custom Development* (ou *Smart Home* si
     Custom n'est pas dispo).
   - **Data Center** : celui qui correspond à votre région :
     - Europe → *Central Europe Data Center*
     - US West → *Western America Data Center*
     - US East → *Eastern America Data Center*
     - Chine → *China Data Center*
     - Inde → *India Data Center*
5. Cliquez sur **Create**.

Tuya vous demande quels produits API activer. Vérifiez que ceux-ci sont
cochés :

- **IoT Core**
- **Authorization** (parfois nommé *Authorization Token Management*)
- **Smart Home Devices Management**
- **Smart Home Family Management**
- **Smart Home Scene Linkage** (optionnel, pour le support futur des scènes)

Cliquez sur **Authorize**.

---

## 3. Récupérer Access ID et Access Secret

1. Dans votre projet, ouvrez l'onglet **Overview**.
2. Sous **Authorization Key**, copiez :
   - **Access ID / Client ID** → c'est votre **Access ID**.
   - **Access Secret / Client Secret** → c'est votre **Access Secret**.

> Traitez l'Access Secret comme un mot de passe. LampControl le stocke dans
> le Keychain macOS, jamais en clair.

---

## 4. Lier votre compte Smart Life

Cette étape donne au projet cloud accès aux lampes que vous avez appairées
dans l'app mobile.

1. Ouvrez l'onglet **Devices** de votre projet.
2. Cliquez sur **Link Tuya App Account → Add App Account**.
3. Ouvrez Smart Life sur votre téléphone → onglet **Me** (Moi) → touchez
   l'icône de scan QR (en haut à droite) → scannez le QR code affiché sur le
   site Tuya IoT.
4. Confirmez dans l'app.

La page liste maintenant votre compte lié, avec son **UID**. Copiez-le.

---

## 5. Choisir le bon endpoint

LampControl remplit automatiquement le champ endpoint quand vous choisissez
une région dans **Réglages**. La correspondance :

| Région | Endpoint |
| --- | --- |
| Europe | `https://openapi.tuyaeu.com` |
| US West | `https://openapi.tuyaus.com` |
| US East | `https://openapi-ueaz.tuyaus.com` |
| Chine | `https://openapi.tuyacn.com` |
| Inde | `https://openapi.tuyain.com` |

Si votre data center n'est pas dans la liste, choisissez **Custom** et
collez l'URL fournie par Tuya dans l'onglet **Overview** de votre projet.

---

## 6. Saisir tout ça dans LampControl

1. Cliquez sur l'ampoule dans la barre de menu.
2. Ouvrez **Réglages**.
3. Collez :
   - Access ID
   - Access Secret
   - Région (LampControl remplit l'endpoint)
   - UID
4. Cliquez sur **Enregistrer**.

Le popover bascule sur l'onglet **Lampes** et lance la synchro. En quelques
secondes vos lampes apparaissent avec un toggle d'allumage — et pour les
modèles RGB, un slider de luminosité et un sélecteur de couleur.

---

## Dépannage

### `Identifiants Tuya incomplets`

Un des quatre champs est vide. Rouvrez Réglages et vérifiez que :

- Access ID et Access Secret ne sont pas inversés.
- L'endpoint correspond au data center choisi à la création du projet.
- L'UID n'a pas d'espace en début ou en fin.

### `sign invalid` / HTTP 1004

Quasi systématiquement signe que votre **horloge système est désynchronisée**
(les signatures Tuya incluent un timestamp). Ouvrez **Réglages Système →
Général → Date et heure**, vérifiez que *Régler la date et l'heure
automatiquement* est activé.

### `permission deny` / HTTP 1106

Le projet cloud n'a pas la permission de parler à vos lampes. Rouvrez votre
projet sur le site Tuya IoT, allez dans **Service API → Authorize** et
vérifiez que tous les produits listés à l'étape 2 sont bien activés.

### Les lampes apparaissent mais ne répondent pas / ne changent pas de couleur

Ouvrez la lampe dans Smart Life et confirmez qu'elle répond. Si oui, notez
le modèle de la lampe et ouvrez une
[issue](https://github.com/hugoinformatique/LampControl/issues) — certains
firmwares exposent des codes de capacités inhabituels que nous ne gérons
peut-être pas encore.

### Erreurs `token expired`

LampControl gère le rafraîchissement de token automatiquement. Si l'erreur
persiste, cliquez à nouveau sur **Enregistrer** pour forcer un refresh du
client mis en cache.

### `device offline`

La lampe est hors-ligne côté Tuya. Coupez/rebranchez la lampe et patientez
une minute. LampControl reflète la vue du cloud ; on ne peut pas joindre une
lampe que le cloud ne joint pas.

---

## FAQ

**LampControl fonctionne-t-il sans internet ?**

Oui, partiellement : Hue, Yeelight, Nanoleaf, WiZ, Elgato, Shelly et une instance
Home Assistant locale fonctionnent sur votre réseau. Tuya, LIFX et Govee passent
par leur cloud respectif.

**Où est stocké mon Access Secret ?**

Dans le Keychain macOS sous le service `LampControl.Tuya`, compte
`tuya-access-secret`. Les autres réglages vivent dans
`~/Library/Application Support/LampControl/settings.json` en JSON brut.

**Puis-je utiliser plusieurs comptes Tuya ?**

Pas encore — l'abstraction multi-fournisseurs de la Phase 2 supportera
plusieurs comptes et plusieurs fournisseurs côte à côte.

**LampControl supportera-t-il les lampes Bluetooth uniquement ?**

Seules les lampes visibles dans l'API Tuya Cloud sont accessibles. Les
lampes Bluetooth qui ne se synchronisent jamais avec le cloud sont hors
périmètre.

**Où signaler un bug ?**

[GitHub Issues](https://github.com/hugoinformatique/LampControl/issues) — merci
d'indiquer la version macOS, la version LampControl, et le modèle de la
lampe.

---

## Philips Hue

LampControl parle directement à votre **bridge Hue** sur le réseau local —
aucune dépendance au cloud Hue.

### Étape 1 — Repérer le bridge

1. Branchez le bridge Hue sur votre box internet (câble Ethernet) et
   alimentez-le. La diode du milieu doit être allumée.
2. Vérifiez qu'il est sur le **même réseau Wi-Fi** que votre Mac.
3. Dans LampControl, ouvrez **Réglages → Fournisseurs → Philips Hue → Détecter
   les bridges**. LampControl interroge `discovery.meethue.com` et liste les
   bridges visibles. Sélectionnez le vôtre.

> Si la détection ne renvoie rien, saisissez l'IP manuellement (visible dans
> l'app Hue → Réglages → Mes appareils Hue → Bridge → Informations réseau).

### Étape 2 — Appairer LampControl

1. **Appuyez physiquement sur le gros bouton rond** au centre du bridge Hue.
2. Dans les 30 secondes, cliquez sur **Connecter Hue** dans LampControl.
3. Une clé d'application est générée et stockée dans le Keychain macOS sous le
   service `LampControl.Hue`.

Vos lampes Hue apparaissent dans l'onglet **Lampes**, avec couleur et
température compatible avec leurs capacités matérielles.

### Dépannage Hue

- **« Bridge Philips Hue non configuré »** — appuyez bien sur le bouton du
  bridge **avant** de cliquer sur Connecter. Recommencez.
- **Aucune lampe détectée** — ouvrez l'app Hue officielle, vérifiez que les
  ampoules apparaissent. Si non, ré-appairez-les dans l'app Hue d'abord.
- **Bridge introuvable sur le LAN** — débranchez/rebranchez le bridge,
  attendez la diode au milieu allumée fixe, et relancez la détection.

---

## LIFX

LIFX expose une API cloud officielle. Il vous faut un **token personnel**.

### Étape 1 — Générer un token

1. Connectez-vous sur <https://cloud.lifx.com/sign_in>.
2. Allez dans **Settings → Personal Access Tokens** (ou directement
   <https://cloud.lifx.com/settings>).
3. Cliquez sur **Generate New Token**, donnez-lui un nom (ex. `LampControl`).
4. Copiez le token affiché — il ne sera plus jamais montré en clair.

### Étape 2 — Saisir dans LampControl

1. **Réglages → Fournisseurs → LIFX**.
2. Collez le token dans **Token LIFX**.
3. **Enregistrer et synchroniser**.

Le token est stocké dans le Keychain macOS sous le service `LampControl.LIFX`.
Les lampes apparaissent dans l'onglet **Lampes**.

### Dépannage LIFX

- **HTTP 401 / token invalide** — le token a été révoqué ou mal copié.
  Régénérez-en un.
- **Aucune lampe** — vérifiez que vos ampoules sont bien synchronisées avec
  l'app LIFX officielle (donc visibles dans le cloud LIFX).
- **HTTP 429 (rate limit)** — l'API LIFX limite à ~120 requêtes/minute par
  token. LampControl rafraîchit toutes les minutes ; si vous spammez les
  contrôles, attendez 30 secondes.

---

## Govee

Govee fournit une API HTTP officielle accessible via une **clé API**
demandée depuis l'app mobile.

### Étape 1 — Demander une clé API

1. Ouvrez l'app **Govee Home** sur iOS ou Android.
2. Allez dans **Mon profil (icône en bas à droite) → menu hamburger ☰ → À
   propos / About Us → Apply for API Key**.
3. Renseignez votre nom et un motif (« macOS menu bar app » suffit).
4. Vous recevez la clé par email sous quelques minutes (parfois quelques
   heures).

### Étape 2 — Saisir dans LampControl

1. **Réglages → Fournisseurs → Govee**.
2. Collez la **clé API** reçue par email.
3. **Enregistrer et synchroniser**.

La clé est stockée dans le Keychain macOS sous le service `LampControl.Govee`.

### Dépannage Govee

- **HTTP 401 / 403** — la clé API n'est pas active ou a été révoquée. Refaites
  la demande dans l'app Govee Home.
- **HTTP 429** — la limite Govee est de **60 requêtes/minute** par clé.
  Espacez les actions ou attendez la prochaine synchronisation auto.
- **Lampe absente** — Govee n'expose qu'une partie de son catalogue via l'API
  publique. Si l'app Govee Home la pilote mais pas LampControl, c'est que le
  modèle n'est pas dans la whitelist Govee Developer (ouvrez une issue avec
  le numéro de modèle, mais le contournement est côté Govee).

---

## Yeelight

Yeelight (Xiaomi) expose un protocole **JSON-RPC en LAN** sur le port 55443.
Aucun cloud, aucun token — mais il faut activer **« LAN Control »** sur
chaque ampoule.

### Étape 1 — Activer le mode développeur sur chaque lampe

1. Ouvrez l'app **Yeelight** (iOS / Android).
2. Sélectionnez votre ampoule.
3. Touchez l'icône réglages (⚙) en haut à droite.
4. Activez **LAN Control** (parfois nommé « Mode développeur » ou « Contrôle
   réseau local »).
5. Notez l'**adresse IP** affichée dans **Informations sur l'appareil**.

> À refaire pour chaque ampoule. Si LAN Control n'apparaît pas, mettez à jour
> le firmware de l'ampoule depuis l'app.

### Étape 2 — Saisir dans LampControl

1. **Réglages → Fournisseurs → Yeelight**.
2. Saisissez l'**IP** (par exemple `192.168.1.42`) — vous pouvez ajouter `:port`
   si votre lampe écoute sur un port custom (rare).
3. Optionnel : un **nom** (sinon LampControl utilise celui rapporté par la
   lampe).
4. **Ajouter et synchroniser**. Répétez pour chaque ampoule.

La liste est stockée en clair dans
`~/Library/Application Support/LampControl/yeelight-settings.json` (pas de
secret à protéger : il n'y a ni clé ni mot de passe).

### Dépannage Yeelight

- **« Délai dépassé »** — LAN Control est désactivé, ou Mac et lampe ne sont
  pas sur le même réseau (attention aux VLAN invités). Vérifiez avec :

  ```bash
  nc -vz 192.168.1.42 55443
  ```

- **Lampe hors ligne** — débranchez/rebranchez la lampe, attendez 30 secondes,
  cliquez sur **Synchroniser maintenant**.
- **L'IP a changé** — Yeelight prend une IP DHCP. Si votre routeur change le
  bail, supprimez l'ancienne entrée (icône poubelle) et ré-ajoutez avec la
  nouvelle IP. Mieux : réservez une IP dans votre routeur.

---

## Nanoleaf

Tout se passe sur le réseau local.

1. **Réglages → Fournisseurs → Nanoleaf**, saisissez l'**adresse IP** du panneau
   (port par défaut : 16021).
2. Maintenez le bouton d'alimentation du panneau 5 à 7 secondes, jusqu'au
   clignotement.
3. Cliquez sur **Appairer et synchroniser**.

---

## WiZ

Rien à activer : LampControl parle à l'ampoule en UDP, port 38899.

1. Relevez l'**adresse IP** dans l'app WiZ, paramètres de l'ampoule.
2. **Réglages → Fournisseurs → WiZ**, saisissez l'adresse et validez.

---

## Elgato Key Light

> Disponible avec la version 2.0. Pas encore testé sur du matériel réel.

1. Relevez l'**adresse IP** dans Elgato Control Center, réglages de la lampe.
2. **Réglages → Fournisseurs → Elgato**, saisissez l'adresse, puis **Ajouter**.

La lampe se pilote sur le réseau local (HTTP, port 9123), sans compte : marche,
luminosité, température de 2900 à 7000 K. Elgato ne publie pas cette API ; une mise
à jour du firmware peut la modifier.

---

## Shelly

> Disponible avec la version 2.0. Pas encore testé sur du matériel réel.

1. Relevez l'**adresse IP** dans l'app Shelly, informations de l'appareil.
2. **Réglages → Fournisseurs → Shelly**, saisissez l'adresse, puis **Ajouter**.

LampControl reconnaît la génération (Gen1 ou Gen2 et suivantes) et affiche chaque
sortie : relais et prises avec leur puissance quand elle est mesurée, volets,
variateurs parmi les lampes.

- **Mot de passe** : les appareils protégés par mot de passe ne sont pas pris en
  charge.
- **Position d'un volet** : elle n'apparaît que si le volet a été calibré dans
  l'app Shelly.

---

## Home Assistant

> Disponible avec la version 2.0.

### Étape 1 : créer un jeton

1. Dans Home Assistant, cliquez sur votre nom en bas à gauche, puis ouvrez
   l'onglet **Sécurité**.
2. Tout en bas, sous **Jetons d'accès longue durée**, créez un jeton nommé
   `LampControl` et copiez-le. Il ne sera plus affiché ensuite.

Ce jeton donne les mêmes droits que votre compte. Pour les limiter, créez-le depuis
un utilisateur Home Assistant qui n'est pas administrateur.

### Étape 2 : connecter LampControl

1. **Réglages → Fournisseurs → Home Assistant**.
2. Saisissez l'adresse, par exemple `homeassistant.local:8123`, et collez le jeton.
3. Cliquez sur **Connecter**, puis cochez les appareils à afficher.

Le jeton est enregistré dans le Trousseau macOS, service
`LampControl.HomeAssistant`. L'adresse et la liste des appareils sont dans
`~/Library/Application Support/LampControl/`, sans secret.

### Adresse locale ou distante

- **Sur votre réseau** : `http://` fonctionne avec une adresse IP, un nom en
  `.local` ou un nom sans point.
- **Depuis l'extérieur** : macOS exige `https://` avec un certificat reconnu.
  LampControl choisit le HTTPS si vous n'indiquez rien pour un nom de domaine.
- **Changer d'adresse** : dès que l'hôte, le port ou `http`/`https` change,
  LampControl efface le jeton enregistré et vous le redemande. Il n'est jamais envoyé
  à une adresse pour laquelle vous ne l'avez pas saisi. Gardez-en une copie dans un
  gestionnaire de mots de passe, ou créez un nouveau jeton.
- **Redirections** : si l'adresse redirige vers une autre, par exemple de `http` vers
  `https`, LampControl ne suit pas. Saisissez directement l'adresse finale.

### Offre gratuite

L'offre gratuite affiche trois entités, dans l'ordre où elles ont été choisies.
Premium lève la limite.

### Dépannage Home Assistant

- **« Jeton refusé »** : il a été supprimé ou mal copié. Créez-en un autre.
- **« Home Assistant bloque ce Mac »** : trop d'essais avec un mauvais jeton.
  Retirez l'adresse du Mac de `ip_bans.yaml`, puis redémarrez Home Assistant.
- **« Connecté, sans mises à jour en direct »** : le WebSocket ne passe pas, souvent
  à cause d'un reverse proxy. Les appareils restent pilotables et l'état est relu
  régulièrement.
- **« Introuvable »** à côté d'un appareil : l'entité a été renommée ou supprimée
  dans Home Assistant. Décochez-la, puis choisissez la nouvelle.
- **Aucune réponse sur le réseau local** : depuis macOS 15, vérifiez que LampControl
  est autorisé dans **Réglages Système → Confidentialité et sécurité → Réseau local**.
