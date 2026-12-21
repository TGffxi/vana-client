## Android 1.0.18 — touch menu reliability

This release builds on signed 1.0.17, without changing its signing identity or graphics engine.

### Touch interaction
- A single primary contact controls each touch gesture; secondary contacts and cancellation no longer cause competing menu selection.
- Taps use the initial touch point. Small motion does not scroll; a genuine swipe remains a swipe even when returning to the start.
- Vertical travel is converted to row scrolling with the correct sign and retained fractional motion; the classic list scrollbar and modern paged lists use the appropriate dispatch paths.
- Avoid pointer focus warps and automatic cursor following during touch gestures. Keyboard/controller navigation retains its normal behavior.
- Disable kinetic menu scrolling and rubber-band bounce on Android, avoiding moving rows under subsequent taps.
- Touch gestures in equipment/storage lists scroll rather than start mouse drag-and-drop.
- Regression tests cover the gesture state machine, direction, reversal, cancellation, jitter, and classic list ownership.

### Installation
Download the signed ARM64 APK from this release. Existing installations using the permanent TGffxi certificate can update directly. Game files and user data remain on the device. No game data is included. Real-device verification across menus, inventories and chat is still required.

For the full fork differences, see the [project overview](https://github.com/TGffxi/vana-client#vanaclient-android--tgffxi-fork).
