# Android UI integration — candidate source

Base: TGffxi Android 0833df0c (release 1.0.16 unchanged).

Imported:
- delphyne modern-touch e2f615b4: complete 49-file delta, with Android-specific entry.rs adaptation and touch event forwarding. Larger theme-configurable touch sizes, swipe scroll, narrow-screen menus, controller hints, status cards.
- arusiasotto feat/mobile-ui-party fbc8ec91: all 29 Mobile UI files (0.1.40), optional install, no automatic permission grants. Party, targets, bag manager, shortcuts, invitations and location widgets.
- TGffxi Touch Controls 2.1, login fix, Gearshift, release identity and signing flow retained.

Validation required before merge: Rust Android and host compilation, UI regression tests, mobile mod API/permissions audit, actual chat/list swipes and gesture ownership, touch controls versus Mobile UI overlays, inventory action safety on retail. Mobile UI requires player approval before enabling permissions; no automatic gear or inventory actions enabled by this integration.

Pending: IBolken nameplates, Catmato window styling, Akreao graphics menu and GPU dependencies, upstream 52 commits. These need independent conflict and compatibility review before integration.

## Android-specific follow-up
- Touch rows default to 1.2 and target size to 40 theme units on Android; themes may override them.
- Cocien heat fix 5ecfd73 adapted: 60 FPS default, one-time migration of 300 FPS, quieter logging.
- Akreao-inspired Enhanced Graphics settings page groups the existing renderer's real options (shadow quality, AO, material maps, colour grading, SMAA, neural rendering, draw distance). This does not add unsupported graphics capabilities. Bloom/reflections/fog/DoF etc. require independent renderer port and profiling.
- Catmato's curved neon-bracket corrections and principal top-edge fixes are already present in the imported base; the remaining hunk needs separate review.
