## Android 1.0.20 — Smartphone UI and VanaGear

Built from the successful internal Android candidate and host regression run [50790518133](https://github.com/TGffxi/vana-client/actions/runs/50790518133).

### Smartphone interface
- Larger, more legible theme text, titles, chat font and touch targets; wider scrollbars and a higher default panel opacity.
- Compact Settings and Mods pages; framed interactive addon dialogs have bounded scrollable bodies with titles kept visible.
- Android system keyboard insets inform the usable UI area without resizing the rendering surface. Active text fields can scroll into view.
- Optional **Settings > Interface > Auto HUD layout**: arrange supported passive HUD panels toward screen corners, preserving the manual layout when disabled. Includes the Mobile UI dock. The mode is off by default; overcrowded layouts may still overlap.

### VanaGear 0.1.20
- Time-aware Movement, Movement_Twilight and Movement_Night sets, selected using Vana'diel time.
- Account for the 18:00–06:00 and 17:00–07:00 activation windows of known Ninja movement gear. Remove the artificial 18% scoring ceiling and value non-stacking ordinary movement bonuses appropriately.
- Update unchanged bundled 0.1.19 installations while preserving existing profiles, settings and custom source files. Rebuild sets once in //vg. Enable Vanagear's Engine and Wear These Sets for the built-in set selector; existing LuAshitacast profiles retain priority.
- Server-specific equipment data and rules apply. This is equipment selection only, not a change to character speed mechanics. Time-dependent combat and casting sets are not fully optimized yet.

### Update
Same package identity and permanent signing certificate as 1.0.19. Rendering engine unchanged. Install the signed APK over the existing installation. Device verification of the new layout, keyboard behavior and in-game equipment selection remains necessary.

[Smartphone UI details](https://github.com/TGffxi/vana-client/blob/android/docs/android-smartphone-ui.md) · [VanaGear details](https://github.com/TGffxi/vana-client/blob/android/docs/vanagear-movement-time.md)
