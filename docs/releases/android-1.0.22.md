## Android 1.0.22 — Floating dual-thumb controls

Touch Controls 2.3.0:
- During gameplay, touch unoccupied space on the left half to move, or the right half to control the camera. Each stick appears centred on the first contact and starts neutral.
- Default diameter is 34% of screen height (formerly 23% before space-dependent shrinkage). Existing movement and camera scale preferences still apply.
- Two fingers can operate independently; crossing the centre keeps the original stick assignment. Release/cancel clears the respective keys and hides the stick.
- Native panels, chat, supported addon regions, action buttons and macros retain touch priority. Menu mode retains the fixed navigation stick; typing disables controls.
- Floating Sticks can be disabled in Touch Controls settings to restore the previous fixed layout.
- Bundled Touch Controls updates in place with the APK, preserving preferences and unrelated files.

Renderer, package identity and permanent signing certificate unchanged. The release workflow checks the existing regressions plus new floating-stick tests. Physical-device testing of touch routing and simultaneous movement/camera is still required.
