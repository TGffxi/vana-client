## Android 1.0.23 — Combat menu touch and VanaFarm

Includes 1.0.22 floating sticks. The previous release attempt passed host and Lua tests but Maven returned HTTP 429 during Android packaging.

- Stable combat-menu scroll viewport, without dragging the entire panel or translating drawn shapes after interaction. Magic and weapon-skill lists use one scroll area and absolute row selection, not concurrent retail paging.
- VanaFarm 0.1.2: opt-in and manually enabled on servers that permit automation. Strict available WS list, TP/readiness diagnostics, release of the mod's own focus at Start and bounded action confirmation. Real dialogs still pause.
- Optional San Magic Burst after the player's own confirmed skillchain against the same target, only learned and usable elemental San spells that can finish before the conservative deadline.
- Stock VanaFarm 0.1.0/0.1.1 installed code migrates without changing permissions or overwriting edited source files. Normal renderer, package identity and permanent signing key unchanged.

New regression tests cover absolute row mapping, scroll ownership, farm state and burst rules. Real Android tap/scroll and permitted-server WS/MB testing remain necessary.
