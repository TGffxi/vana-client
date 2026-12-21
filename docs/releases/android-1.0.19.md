## Android 1.0.19 — restore text entry

- Restore the Android system keyboard for in-game chat, search, editable menu fields and Lua mod input instead of unconditionally suppressing the IME in the world phase.
- Open it for actual text editing, not ordinary menu navigation. Re-tapping a focused field can request the keyboard again without resetting composition.
- Forward committed IME text to the custom menu edit handlers; retain chat composition behavior and the FFXI software keyboard fallback.
- Keep the 1.0.18 touch-scroll correction, graphics engine, existing app identity and permanent signing certificate unchanged.
- Added IME policy and text-commit regression tests. Physical Android device and keyboard validation remains required.
