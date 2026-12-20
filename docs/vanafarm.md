# VanaFarm 0.1.0 (Android candidate)

Optional mod, intended only for servers which explicitly permit automated combat. No anti-cheat bypass, network or packet permissions, and no automatic enable or permission grants. Not an EasyFarm port; independently uses existing VanaClient actions and UI.

Open with //vanafarm after loading via the Mods page and granting automation manually. Select radius and a currently usable weapon skill, press Start. Session takes a copy of the initial x/z coordinates; only a new Start changes it. Targeting considers living, visible, targetable, unclaimed monsters within this fixed circle, excludes pets and other players' claims. No user-configurable monster filter or AutoMB dependency. 1000 TP threshold, normal checked attack and weapon skill actions. Stop (also //vanafarm stop) stops addon-directed movement; ongoing melee combat is left under the player's manual control. Closing the window, changing zone/job, K.O., an event, unavailable character or leaving the radius stops the session. Returning to the original point uses normal autorun, not teleport or pathfinding; blocked movement times out. This initial candidate needs device and permitted-server testing, particularly movement around obstacles and action timing.

CI validates Lua syntax, state regressions and Android packaging without publishing. Release 1.0.17 remains unchanged.
