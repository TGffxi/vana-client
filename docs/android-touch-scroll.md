# Android touch list reliability

Separate real contact tracking from the mouse cursor. A single unclaimed finger owns the UI pointer, and a swipe remains a swipe even if it ends near its start. Genuine taps use the original position, cancelled touches never select, and PointerGone prevents cross-contact pointer deltas. The classic UI no longer moves focus on finger hover or warps the pointer after a finger interaction.

Classic focused list bodies use the actual scroll site and drawn focus row; title settings share the normal scrollbar dispatch. Modern paged lists use per-contact travel rather than accumulated mouse position changes; mouse drag-and-drop remains unchanged, and touch list drags scroll instead. On Android modern ScrollAreas have no inertial coast or rubber-band bounce, and touch mode does not request automatic cursor-follow scroll. Navigation keys still restore normal cursor following.

Host tests cover tap jitter, direction, reversal, separate contacts, cancellation, and classic list ownership. Android compilation and packaging run on the isolated android-touch-scroll branch. The candidate needs actual device retesting across settings, inventory, magic/equipment and mod lists. No renderer, signing, release version, or VanaFarm changes.

Small sub-threshold motion is retained only as raw contact data, not forwarded as mouse motion to widgets. Native map/slider drags outside list bodies still receive movement after the threshold. The test runner's unrelated third-party apt source is excluded so Ubuntu dependencies can install.
