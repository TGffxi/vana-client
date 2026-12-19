# Akreao complete source integration — staged, not a release

Pinned source: akreao/vana-client develop 87c2a36c9a9c8032b130e604c2034e760193bca5
Three-way base: 8193525272fb53b3a54d15235032f79462b80e4f
TGffxi UI and VanaGear base: 1940549faef29161e79871f57aacfff1787094e3

The intended scope is the full Akreao development, including enhanced graphics, renderer and performance, native Lua APIs and UI, while keeping Android platform support, Gearshift compatibility and TGffxi signing/release identity.

The full tree diff has 473 paths. 398 non-overlapping paths are staged, 13 more have been three-way merged, 2 already match, 57 need three-way reconciliation, and 3 upstream CI/release files are held for explicit review. No upstream GitHub Actions workflow is installed or executed by this import. This branch is intentionally NOT build-ready. In particular, changed renderer APIs may require their corresponding conflicted call sites.

## Conflicting paths (ours retained until resolved)
- `Cargo.lock`
- `MODLOG.md`
- `README.md`
- `catalogue/mods.json`
- `crates/vana-client/Cargo.toml`
- `crates/vana-client/assets/mods/gearshift/mod.toml`
- `crates/vana-client/assets/mods/hotbar/mod.toml`
- `crates/vana-client/assets/mods/hotbar/src/data.lua`
- `crates/vana-client/assets/mods/hotbar/tests/sticky_save_failures.lua`
- `crates/vana-client/src/cabx.rs`
- `crates/vana-client/src/client/configui.rs`
- `crates/vana-client/src/client/creator.rs`
- `crates/vana-client/src/client/event.rs`
- `crates/vana-client/src/client/fep.rs`
- `crates/vana-client/src/client/firstrun.rs`
- `crates/vana-client/src/client/flyover.rs`
- `crates/vana-client/src/client/game_ui.rs`
- `crates/vana-client/src/client/hudtop.rs`
- `crates/vana-client/src/client/macros.rs`
- `crates/vana-client/src/client/mod.rs`
- `crates/vana-client/src/client/modern/config.rs`
- `crates/vana-client/src/client/modern/extras.rs`
- `crates/vana-client/src/client/modern/hud.rs`
- `crates/vana-client/src/client/modern/items.rs`
- `crates/vana-client/src/client/modern/kit.rs`
- `crates/vana-client/src/client/modern/lobby.rs`
- `crates/vana-client/src/client/modern/mod.rs`
- `crates/vana-client/src/client/modern/modmgr.rs`
- `crates/vana-client/src/client/modern/modwin.rs`
- `crates/vana-client/src/client/modern/padwin.rs`
- `crates/vana-client/src/client/modern/points.rs`
- `crates/vana-client/src/client/modern/shot.rs`
- `crates/vana-client/src/client/modern/status.rs`
- `crates/vana-client/src/client/net.rs`
- `crates/vana-client/src/client/select.rs`
- `crates/vana-client/src/client/swkbd.rs`
- `crates/vana-client/src/client/synth.rs`
- `crates/vana-client/src/client/textcmd.rs`
- `crates/vana-client/src/client/twofa.rs`
- `crates/vana-client/src/dat/dialog.rs`
- `crates/vana-client/src/dat/font.rs`
- `crates/vana-client/src/dat/ui.rs`
- `crates/vana-client/src/event_vm.rs`
- `crates/vana-client/src/install.rs`
- `crates/vana-client/src/main.rs`
- `crates/vana-client/src/modpack.rs`
- `crates/vana-client/src/net/pol/mod.rs`
- `crates/vana-client/src/net/tls.rs`
- `crates/vana-client/src/render/effects.rs`
- `crates/vana-client/src/render/mod.rs`
- `docs/lua-mods.md`
- `docs/modding/reference/events.md`
- `docs/modding/reference/game.md`
- `docs/modlog/2026-11-12-city-openings.md`
- `docs/modlog/2026-11-12-playonline-register-146.md`
- `docs/modlog/2026-11-17-zone-in-handler-walk.md`
- `docs/modlog/2026-11-19-unload-marks-166.md`

## Infrastructure held for review
- `.github/workflows/ci.yml`
- `.github/workflows/known-builds.yml`
- `release/build-dlss.sh`

## Acceptance criteria
- Reconcile all relevant conflicts against pinned source rather than replace TGffxi files wholesale.
- Keep Android NDK, APK ID, permanent signing key, update channel, login fixes, touch event routing, UI recovery, mobile UI, VanaGear and TGffxi Gearshift.
- Integrate Akreao renderer feature checks and expose only supported options. Keep advanced effects optional and off by default on mobile where necessary; verify Mali Vulkan and memory limits.
- Compare complete Lua API registrations, signatures, permissions and events; do not silently remove existing APIs. Preserve TGffxi LuAshitacast compatibility.
- Host and Android compile checks, all existing regressions, graphics feature fallback and real-device thermal/performance tests before merging.
- Do not publish a release or install this candidate.

## Subsequent reconciliations
Four overlapping Lua files (docs, input, runtime, vm) were three-way merged without overlapping line edits; compile and behavioral verification are pending.

Lua runtime entry, bundled mod installer and vana.lua were merged. Chat height cap now uses touch chrome dimensions. Android APK download/install and TGffxi update repository retained while integrating upstream updater changes. All require compilation and device verification.

Configuration and SettingsUi merged, retaining Android path/recovery/FPS and optional Enhanced Graphics filtering. Renderer culling, UI and upload merged. Remaining render/mod.rs and effects.rs need explicit reconciliation of asynchronous pipeline compilation, texture streaming and Akreao HDR/effect changes. Settings labels and migration behavior still need verification against the modern config pages.
