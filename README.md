<p align="center"><img src="assets/vana-client.png" alt="vana-client icon" width="160"></p>

<p align="center"><a href="https://ko-fi.com/K3K51TO6S1"><img src="https://ko-fi.com/img/githubbutton_sm.svg" alt="Support me on Ko-fi"></a></p>

# VanaClient Android — TGffxi fork

A native ARM64 Android adaptation of [lenonk/vana-client](https://github.com/lenonk/vana-client), focused on phones and gaming handhelds. The upstream Rust client and LandSandBoat game compatibility remain the foundation.

**[Download the latest signed Android APK](https://github.com/TGffxi/vana-client/releases/latest)** · [Android source](https://github.com/TGffxi/vana-client/tree/android) · [Installation guide](https://github.com/TGffxi/vana-client/blob/android/docs/installing-android.md) · [Builds and tests](https://github.com/TGffxi/vana-client/actions)

## What is different from upstream?

| Area | TGffxi Android changes |
| --- | --- |
| Native Android | ARM64 APK, Android lifecycle and surface handling, immersive fullscreen, JNI/storage and on-screen keyboard support, Android mouse and multi-touch events, Vulkan-capable devices. No Wine or desktop client required. |
| Setup and login | Android first-run setup, existing shared-storage/SD-card installation or official game-file download, FXPK/LZMS and LZX cabinet extraction, improved RAR diagnostics, recovery of existing game paths, login form fitted to the display and font fallback. |
| Touch Controls 2.2.0 | Transparent two-stick layout, left movement and right camera/menu navigation, separate Num0 and Tab targeting, OK/Cancel/Menu, native Ctrl/Alt macro bar with ten slots, adjustable size/opacity/dead zone, contextual hiding during chat and menus, safe release of held keys. |
| Modern UI | Modern enabled by default and repaired on Android; larger touch targets, narrow-screen layouts, chat and list swipes, controller hints and UI recovery/export/restore without removing accounts or game data. |
| Mobile UI 0.1.41 | Optional modern party/alliance display, selectable combat target list, location/status strip, bags manager with search/sorting, invitation/trade alerts and addon dock. Touch Controls respects its visible HUD regions and frees covered controls. |
| Performance and graphics settings | 60 FPS default (migration of old 300 FPS default), quieter logging, FPS settings and an enhanced graphics settings page for existing shadow/AO/material/colour/SMAA/distance options. No new renderer, shader pipeline or neural-rendering implementation is imported by this UI work. |
| Gearshift 0.2.21 | Integrated source with GearSwap, LuAshitacast, Ashitacast XML and Spellcast profile support, compatibility adapters and automatic gear-set builder; improved selection of owned augmented copies. Install/load separately as needed. |
| VanaGear 0.1.20 | Optional bundled alternative for Vanadreams: gear-set building, automatic equipment selection, owned/bag/augment matching, and time-aware day/twilight/night movement sets. Gearshift and vc-vanagear cannot be loaded together. |
| Additional addon fixes | Hotbar key reassignment, compact overlay scaling and subjob settling; completion-log quest filtering; case-insensitive protection of game-command aliases; retail macro import title/copy feedback. These source integrations are not a claim that every modified standard mod is preinstalled or served by every download catalogue. |
| Smartphone UI (1.0.20) | Larger text, clearer panels, touch-friendly controls, compact Settings/Mods views, scrollable addon dialogs, Android keyboard insets and optional corner-based HUD arrangement. Manual layout preserved. |
| Android text input | Version 1.0.19 restores the native Android system keyboard for chat and actual menu text fields, with the FFXI software keyboard retained as a fallback. |
| Signed updates | Dedicated application identity `org.vanaclient.tgffxi`, increasing version codes, permanent certificate pin, signed-only APK publishing, strict signature/package verification and downloadable SHA-256 checksum. |
| Touch reliability update | Version 1.0.18 separates taps from swipes, retains one finger owner, suppresses touch jitter and focus warps, corrects scroll direction/row travel, and disables kinetic menu scrolling and rubber-band bounce on Android. Release publication is gated by CI; real-device validation remains necessary. |

## Releases and installation

- Use the **latest published release**, not an internal debug build. Android updates using the permanent TGffxi signing certificate preserve the existing app installation and its data when Android accepts the upgrade.
- The APK does not contain FINAL FANTASY XI data. Use the official installer or point the app to an existing installation. Grant the required shared-storage permission.
- Touch Controls, Mobile UI and vc-vanagear are supplied by the Android bundle; optional mods must be enabled/authorized as needed. Use either Gearshift or VanaGear, not both. Existing independent mod installations are not indiscriminately overwritten.
- Server rules apply to mods; no official Square Enix support or universal server compatibility is claimed.

## Development and comparison

The `android` branch is the release source. The default branch is retained for upstream tracking and the project overview. The complete historical source delta is available through the [GitHub comparison](https://github.com/TGffxi/vana-client/compare/master...android), with details in the [Android integration notes](https://github.com/TGffxi/vana-client/blob/android/docs/android-ui-integration.md), [Gearshift documentation](https://github.com/TGffxi/vana-client/blob/android/docs/mods/gearshift.md) and [release history](https://github.com/TGffxi/vana-client/releases). The upstream branch has continued to develop independently; not every later upstream change has been merged.

Acknowledgements: lenonk and upstream contributors; Android-port contributors; delphyne (touch/narrow layouts), Arusia (Mobile UI), Cocien (thermal defaults), and Akreao (selected independent UI/addon improvements). The experimental full Akreao renderer integration is not part of the public Android release line.

---

## Original upstream project

A native client for FINAL FANTASY XI, written in Rust, for [LandSandBoat](https://github.com/LandSandBoat/server)
(LSB) servers. It runs without Wine and without PlayOnline: it reads the game's data files and talks to the
server directly.

The goal is a faithful clone of the retail client first. Its menus, sprites, fonts, motions and cameras are rebuilt
from the game's files and from the behaviour of the original executable. Improvements come after that.
Retail limits that only existed because of 2002 hardware, like the 30 fps cap, become settings.

It runs on Linux (x86-64 and ARM), Windows and macOS (Apple Silicon and Intel); builds of each are on the
[releases page](https://github.com/lenonk/vana-client/releases).

If you're having trouble or just want to chat, join us on [Discord](https://discord.gg/9WNtDsdw9y).

## Two interfaces

The client has two interfaces, switched at any time in Config > Settings > Client > Interface:

- **Classic**: the retail client's windows, drawn from the game's menu files as the original draws them.
- **Modern**: a new interface over the same game rules: movable windows, a command menu, mouse support everywhere,
  tooltips, a minimap, a chat window with tabs, and one consistent set of controls and keys (see
  [docs/modern-ui.md](docs/modern-ui.md)).

| Modern | Classic |
|---|---|
| ![Items in the modern interface](docs/screenshots/modern-items.jpg) | ![Items in the classic interface](docs/screenshots/classic-items.jpg) |
| ![Config in the modern interface](docs/screenshots/modern-config.jpg) | ![Config in the classic interface](docs/screenshots/classic-config.jpg) |

## Status

Playable on a local LSB server: login and the lobby, zones, NPCs and events, combat, the main menu and its windows,
trading and the auction house, music, gamepads and Lua mods. The full list is in [docs/status.md](docs/status.md).

## Documentation

- [Installing](docs/installing.md): downloading the client, first-time setup, connecting to a server
- [Installing on Android](docs/installing-android.md): APK install, permissions, game files, Touch Controls, mods
- [Status](docs/status.md): what works today
- [Building](docs/building.md): requirements, build, release builds ([Windows with MSVC](docs/building-windows.md))
- [Game data](docs/game-data.md): installing and updating the game files
- [Playing and configuration](docs/configuration.md): starting the client, accounts, `config.json`
- [Gamepad](docs/gamepad.md): buttons, the Controller window, pad settings
- [Server certificates](docs/certificates.md): how server keys are pinned, `trust-server`
- [Writing mods](docs/modding/README.md)
- [For developers](docs/developers.md): MODLOG, tests, offscreen tools

## Disclaimer

This is an unofficial fan project. It is not affiliated with, endorsed by or supported by Square Enix.
FINAL FANTASY is a registered trademark of Square Enix Holdings Co., Ltd. The repository contains no game data and
no code from the original client. To use it you need the game files from Square Enix's installer.

## License

vana-client is released under the [MIT License](LICENSE).

Bundled third-party files keep their licenses: the Fira Sans, Inter and JetBrains Mono fonts are under the SIL
Open Font License (the texts are beside them in `crates/vana-client/assets/fonts`), and SMAA's area and search textures in
`crates/vana-client/src/render/smaa` are under MIT (Jimenez et al., the text is beside them). The game's files are Square Enix's and are not
covered by this license.
