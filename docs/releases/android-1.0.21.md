## Android 1.0.21 — Smartphone readability

Follow-up to 1.0.20 addressing the phone screenshot in which the login form remained too small.

- Larger modern login form on Android, with a 64% height target bounded by width and the keyboard-safe viewport. Larger login labels and matching hit-test geometry.
- Density-aware phone UI scaling, larger minimum text, touch targets, row spacing and chat text; old low Android Interface Size values migrate to 60%.
- Scrollable oversized modern panels and interactive addon windows; compact character selection and creation, and login dropdowns bounded to the usable viewport.
- Preserve the renderer, existing HUD layout options, VanaGear, package identity and permanent signing certificate.
- Fix host and Android Rust compilation errors in the login viewport argument and preview call.

Publication requires the existing signed release checks plus mobile readability regressions. Real-device verification remains necessary; fixed retail artwork and custom addon canvases may require separate layout work.
