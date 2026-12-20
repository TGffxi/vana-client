# VanaGear integration (optional)

Source: arusiasotto/vana-client commit 4f3f57311336f158204f5bd2d84b30dbd909bc4e, vc-vanagear 0.1.19.
All 83 files are included, with tests and data. Android installs it as an optional mod, without permission grants or automatic enabling; existing installations remain untouched.

Upstream explicitly targets the Vanadreams private server. Do not run VanaGear and Gearshift simultaneously: both register /gs and /lac and hook outgoing actions. For official FFXI prefer TGffxi Gearshift; VanaGear's data, set scoring, cache and user interface can be ported after compatibility verification. No assumption of official-server correctness.

The bundled VanaGear Lua compatibility environment is NOT a replacement for TGffxi's expanded LuAshitacast compatibility (GCInclude, GCDisplay, status/recast, modes). Keep those changes. The upstream VanaGear module's declared permissions include packet read/write and automation; explicit user approval is required.

Validation pending: compile Android, verify APIs, run upstream tests, check data and command conflicts.
