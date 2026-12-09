# OpenWrt Family Control

A small local-first parental internet-access control project for OpenWrt.

**Status: design phase; there is no installable release yet.** Do not run installation commands on a production router.

The initial target is OpenWrt 25.12.x with LuCI, firewall4 and APK. The intended MVP provides manual allow/block for selected home-network devices and safe reversal of changes.

It cannot disable cellular internet on a child's iPhone. Changing a device MAC, alternate routes, VPNs and some offloading/topology configurations can affect enforcement.

See [SPECIFICATION.md](SPECIFICATION.md) and [ARCHITECTURE.md](ARCHITECTURE.md).
