## Android 1.0.26 — VanaFarm WS dispatch

VanaFarm 0.1.4 uses the normal typed weapon-skill command with the already selected target, in place of its previous native ability wrapper. It rechecks TP, combat state, target and action readiness immediately before dispatch. Facing correction is separated from command submission when needed. Added WS command diagnostics and regressions. Stock VanaFarm 0.1.3 migrates in place. HUD packing, floating sticks, San burst selection, renderer and signing identity remain unchanged.

This is a targeted alternative to the failing WS path; the native crash cause is not confirmed without a device trace. Runtime testing on a permitted server is still required.
