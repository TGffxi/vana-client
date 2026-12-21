## Android 1.0.25 — Addon touch priority

Retains the automatic HUD placement and VanaFarm 0.1.3. Touch Controls 2.3.1 uses all currently drawn native and addon window rectangles, including open dropdowns, before claiming a finger. VanaFarm's radius, weapon skill and Start/Stop controls therefore retain touch priority regardless of automatic position. A window moving over an active stick cancels the affected input as before. Floating sticks draw below windows instead of over them; fixed controls still avoid protected regions.

Adds regression coverage for addon and dropdown taps, immediate geometry changes, and cancellation of an existing stick. Renderer, manual layout, package identity and permanent signing certificate unchanged. Physical device verification remains required.
