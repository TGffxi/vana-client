## Android 1.0.24 — HUD overflow and San recast fallback

Includes all 1.0.23 combat-menu/WS changes and floating sticks. Auto HUD layout still prefers the corners, then uses free top and bottom strips and progressively space nearer the middle. If no collision-free position exists it minimizes overlap rather than returning to a crowded corner. Chat keeps its special placement. VanaFarm HUD is also managed. Manual layout and renderer remain unchanged.

VanaFarm 0.1.3 is bundled in the APK: the stock 0.1.2 update preserves preferences and manual activation. Confirmed skillchains try every matching learned San spell with live recasts; a ready alternative is preferred over waiting. If a recast can finish in time, recheck while the burst window is open. No incorrect element or lower-tier spell. Optional and only for servers permitting automated combat.

New regression coverage includes saturated sides, top/bottom spillover, wide HUDs, consecutive chain cooldown fallback and expiry. Actual device and server verification remain necessary.
