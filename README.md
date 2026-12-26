# LampControl

> Your lamps and your home from the Mac menu bar. **Philips Hue, LIFX, Tuya /
> Smart Life, Govee, Yeelight, Nanoleaf, WiZ, Elgato Key Light, Shelly**
> directly, and the rest through **Home Assistant**: climate, covers, vacuums,
> plugs, fans, scenes.
>
> 🇫🇷 [Lire ce README en français](README.fr.md)

[![Latest release](https://img.shields.io/github/v/release/hugoinformatique/LampControl?label=release)](https://github.com/hugoinformatique/LampControl/releases/latest)
[![macOS 13+](https://img.shields.io/badge/macOS-13%2B-blue)](https://www.apple.com/macos/)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

LampControl lives in your macOS menu bar. Click the lightbulb icon to toggle
your lamps, change brightness, pick a colour, or apply a group scene without
leaving whatever you're doing.

## Supported devices

> Elgato, Shelly and Home Assistant come with version 2.0, which is not published
> yet. The latest download supports the first seven brands of the table.

| Brand | Access | Internet? |
| --- | --- | --- |
| Philips Hue | Local bridge (LAN) | No |
| LIFX | Cloud (personal token) | Yes |
| Tuya / Smart Life | Cloud (Access ID + Secret + UID) | Yes |
| Govee | Cloud (Developer API key) | Yes |
| Yeelight | Direct LAN (developer mode) | No |
| Nanoleaf | Local LAN (auth token) | No |
| WiZ | Direct LAN (UDP) | No |
| Elgato Key Light | Direct LAN (HTTP) | No |
| Shelly Gen1 and Gen2+: relays, plugs, covers, dimmers | Direct LAN (HTTP) | No |
| Home Assistant | Your instance (access token) | Only if your instance is remote |

**Through Home Assistant**, LampControl shows the entities you pick among these
domains: `light`, `switch`, `climate`, `cover`, `vacuum`, `fan`, `scene` and
`script`. Others (locks, alarms, cameras, sensors) are not supported.

**Not supported directly**: TP-Link Kasa and Tapo, HomeKit, Matter. They go
through Home Assistant; the reasons are in
[docs/ROADMAP-2.0.md](docs/ROADMAP-2.0.md) (French).

Elgato does not publish its local API: the integration relies on community
documentation. Elgato and Shelly have not been tested on real hardware yet.

**Compatible OEMs (no extra setup):** Ledvance Smart+ Wi-Fi and Sylvania
Smart Wi-Fi bulbs use the Tuya / Smart Life backend — pair them in the
Smart Life app, then they appear under the Tuya integration in LampControl.

Configure as many or as few as you like: everything shows up in a single list,
with a filter by kind of device.

---

## Features

- 🪶 **Lightweight menu-bar app** — no dock icon, no Electron, ~5 MB.
- 🌐 **Ten integrations in one app**: nine brands and Home Assistant (also covers Ledvance & Sylvania Smart Wi-Fi via Tuya).
- 🏠 **Climate, covers, vacuums, plugs, fans and scenes** next to your lamps.
- 💡 **Toggle, dim and recolour** any compatible bulb.
- 🎨 **Group scenes** — select multiple RGB lamps and apply one colour.
- 🔁 **Auto-sync** every 60 seconds, and live with Home Assistant.
- 🔐 **Keychain-stored secrets** — tokens, API keys and bridge keys never touch plain text files.
- 🚀 **Auto-update via Sparkle** — push to `main`, users get notified next launch.
- 🆓 Open source under the MIT licence.

## Install

### Option A — Download the DMG

1. Grab the latest DMG from the
  [Releases page](https://github.com/hugoinformatique/LampControl/releases/latest).
2. Open `LampControl.dmg`, drag `LampControl.app` to `/Applications`.
3. **First launch — bypass Gatekeeper** (the app is ad-hoc signed until we
   enrol an Apple Developer ID; see [known limitations](#known-limitations)).
   On macOS 14+ the right-click → Open trick no longer works on its own:
   1. Double-click `LampControl.app` once. macOS shows
      *"Apple could not verify «LampControl»…"*. Click **Done** —
      **not** *Move to Trash*.
   2. Open **System Settings → Privacy & Security**.
   3. Scroll to the **Security** section at the bottom. You'll see:
      *"«LampControl» was blocked to protect your Mac."* with an
      **Open Anyway** button.
   4. Click **Open Anyway** and authenticate (Touch ID or password).
   5. A new dialog appears with an **Open** button — click it. The app
      starts and macOS remembers your choice.
4. The lightbulb icon appears in your menu bar. Updates delivered through
   Sparkle do not re-trigger this prompt — only the very first install does.

### Option B — Build from source

```bash
git clone https://github.com/hugoinformatique/LampControl.git
cd LampControl
./scripts/build_app.sh
open dist/LampControl.app
```

Requires macOS 13+, Xcode 15.4+ command-line tools, and Swift 5.9+.

## Quick start

1. Click the lightbulb in your menu bar.
2. Open **Settings → Providers**.
3. Pick the brands you own and follow the dedicated section in the
   [configuration guide](docs/CONFIGURATION.md):
   - **Tuya** — Access ID + Secret + UID + region (~5 min).
   - **Philips Hue** — auto-discover the bridge, press its physical button,
     click *Connect*.
   - **LIFX** — generate a personal token at
     [cloud.lifx.com/settings](https://cloud.lifx.com/settings) and paste it.
   - **Govee** — request an API key from the Govee Home app (*About → Apply
     for API Key*).
   - **Yeelight** — enable *LAN Control* on each bulb in the Yeelight app,
     then add its IP.
   - **Elgato** and **Shelly**: add the IP address of the device.
   - **Home Assistant**: address and long-lived access token, then pick the
     devices to show.
4. Lamps appear in the **Lamps** tab as soon as a provider is connected.

The full bilingual walkthrough lives in
[docs/CONFIGURATION.md](docs/CONFIGURATION.md) (English) and
[docs/CONFIGURATION.fr.md](docs/CONFIGURATION.fr.md) (French).

## Auto-updates

LampControl uses [Sparkle](https://sparkle-project.org/) for in-app updates.

- Open **Réglages → Mises à jour** to check manually or toggle automatic
  checks / installs.
- Updates are signed with an EdDSA key; only releases signed by the project's
  maintainers will install.
- Right-click the menu-bar icon to access **Check for Updates…** without
  opening the popover.

## Premium

The free plan covers two lamps and, in version 2.0, three Home Assistant entities
(threshold still to be confirmed). Premium is a lifetime licence at €5.99, sold
through Polar. Details in [docs/PREMIUM.fr.md](docs/PREMIUM.fr.md) (French).

## Roadmap

- **Phase 1:** Tuya support, auto-update, bilingual docs, public release. ✅
- **Phase 2:** Vendor abstraction + Philips Hue, LIFX, Govee, Yeelight. ✅
- **Phase 3:** Free and Premium plans, lifetime licence sold through Polar. ✅
- **Phase 4:** Your home from the menu bar (version 2.0), in progress.
- **Phase 5:** Apple notarisation.

Matter and HomeKit: feasibility study in
[docs/ROADMAP-2.0.md](docs/ROADMAP-2.0.md) (French).

## Known limitations

- 🔓 **Ad-hoc signature only.** Until a paid Apple Developer ID is enrolled,
  Gatekeeper will warn on first launch. Right-click → *Open* once and macOS
  remembers your choice.
- 🌍 The interface is available in English, French and Spanish. The
  configuration guide is available in English and French.

## Contributing

PRs welcome. Please read [CONTRIBUTING.md](CONTRIBUTING.md) before opening one.

## Licence

[MIT](LICENSE) © 2026 Hugo Informatique.

LampControl bundles [Sparkle](https://sparkle-project.org/), distributed under
the MIT licence.
