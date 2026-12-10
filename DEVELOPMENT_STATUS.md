# Development status

**v0.1.0-r1** targets OpenWrt 25.12.x, initially Redmi Router AX6S (`mediatek/mt7622`, `aarch64_cortex-a53`). The implementation is under review in [draft PR #1](https://github.com/Ganzzis/luci-app-family-control/pull/1).

## Implemented

- Passive discovery from LAN neighbor tables and DHCP leases, MAC enrollment and device aliases.
- Routed IPv4 and IPv6 WAN blocking, persisted UCI settings and local unblock-all recovery.
- Dedicated nftables table, rule validation, detection of conflicting flow offload, and nft cleanup during package removal.
- Responsive LuCI view with English and Russian packages.
- Reproducible SDK build script for the pinned OpenWrt 25.12.6 SDK and GitHub Actions checks with APK artifacts and SHA-256 checksums.

## Verification

| Check | Result |
| --- | --- |
| Shell and JavaScript syntax, RPC metadata JSON, English/Russian message coverage and privileged input validation | Passed locally |
| Real nftables in an isolated Linux network | Passed IPv4 and IPv6 block/restore, unaffected peer and LAN/router access, and persistence across replacement of the fw4 table |
| OpenWrt 25.12.6 x86_64 userspace | Passed discovery, RPC input validation, UCI persistence, service restart, offload detection and unblock-all. The container kernel lacks the nft reject expression used by stock fw4, so the local fixture omits the stock reject lines. Family Control rules were checked and applied with real nftables. |
| OpenWrt SDK 25.12.6, mediatek/mt7622 | Main and Russian translation APKs built. Inspected both APK manifests and verified their checksums. |
| APK install, upgrade and removal in OpenWrt 25.12.6 x86_64 userspace | Passed. Upgraded from r1 to a test-only r2, verified the saved block and live table remained, then verified removal cleaned up only the owned table. |
| LuCI on Chromium in OpenWrt userspace | Passed at 360 px and 1280 px. Verified English and Russian, enrollment, safe alias rendering, blocking and unblock-all. |
| Redmi AX6S and Safari on iPhone | Pending physical validation |

## Remaining validation and limits

- Run [the hardware checklist](docs/TEST_PLAN.md) on Redmi AX6S. It includes a real reboot, stock `fw4 check`, established sessions, LAN access, WAN topology and offloading variations, and package lifecycle checks.
- Discovery is passive. The last confirmed time is shown when a reachable neighbor has kernel confirmation data.
- Enforcement depends on the source MAC being visible and egress belonging to the configured stock `wan` zone. MAC changes, VPN or alternate gateways, third-party acceleration, and mobile data can bypass it. See [the architecture notes](ARCHITECTURE.md).
