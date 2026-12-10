# Family Control — product specification

See [Development status](DEVELOPMENT_STATUS.md) for implemented behavior and test results.

## Goal
Local parental internet-access control in OpenWrt LuCI. A parent using the home LAN can select a managed device and switch its WAN access on or off.

## MVP acceptance criteria
1. OpenWrt 25.12.x, firewall4, LuCI. Check actual device architecture and package manager before installation.
2. Discover clients from router neighbors/leases and show hostname, IP, MAC, last seen (when available). Never infer a unique identity from IP alone.
3. Explicitly enroll a client by verified MAC address and assign an alias.
4. Toggle per-device WAN access, both IPv4 and IPv6, with a clear applied/error state.
5. Apply rules without replacing user firewall configuration. Persist after reboot/reload.
6. Restore access to every enrolled device via local recovery command.
7. Removal is limited to files/rules created by Family Control; existing custom firewall configuration remains untouched.
8. No cloud account, outbound telemetry, or third-party access.
9. Treat unknown or randomized MAC addresses, alternate LAN/VLANs, mobile data, VPN clients and offloading as documented bypass/coverage limits.

## Out of scope for v0.1
Remote access, Telegram bot, internet schedules, DNS filtering, screen-time limits, mobile-data control, circumvention-resistant device identification.

## Security
- No remote web admin exposure; LuCI uses existing authentication.
- All privileged actions behind minimal rpcd ACLs; strict MAC and action validation.
- Never run untrusted shell fragments constructed from device labels.
- Fail safely: if installation or reload fails, preserve router access and offer unblock-all.
- Do not silently disable IPv6, hardware flow offloading or existing firewall rules.

## Test matrix
- IPv4/IPv6 WAN denial; other clients unaffected
- Restore and reboot; firewall reload
- Established sessions, DNS, IPv6 temporary addresses
- MAC randomization, changed MAC, bridged vs routed interfaces
- Offloading enabled/disabled, VPN egress routes, router DNS proxy
- No lockout of administrator device; safe uninstall
- LuCI on iPhone Safari, small screen
- APK installation and dependency resolution on tested OpenWrt target

No install command is published until the package is built and its installation/rollback path tested.
