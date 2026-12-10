# Changelog

## v0.2.1-r1 (early release candidate)

- Dashboard refresh with compact discovery, device actions, an inline duration picker and explicit access status.
- Remove devices from management through LuCI and clear their active restrictions.
- Apply managed-device filtering before transparent proxy redirection. Preserve timed and indefinite policies and emergency recovery.
- Add transparent proxy packet-path regression coverage and preparation for a public repository.
- Add a BusyBox-compatible APK installer with signed release manifests, configuration backup and rollback.

The owner accepted the application build on Redmi AX6S running OpenWrt 25.12.5 with Forkop and iPhone Safari. Installer checks are reported separately. [Development status](DEVELOPMENT_STATUS.md)

## v0.2.0-r1 (test build)

- Redesigned bilingual dashboard, device icons, search and collapsible device details.
- Timed MAC blocks with native nftables timeouts, an expiry countdown and NTP-assisted restoration of pending timers after a router reboot.
- SDK-built APKs and automated packet, package lifecycle and browser tests.

[Source checkpoint](https://github.com/Ganzzis/luci-app-family-control/tree/v0.2.0) · [CI results and artifacts](https://github.com/Ganzzis/luci-app-family-control/actions/runs/48400972104)

## v0.1.0-r1 (test build)

- Local discovery and enrollment, IPv4/IPv6 WAN blocking by MAC, persistent configuration and emergency recovery.
- Initial OpenWrt 25.12 SDK build and LuCI views in English and Russian.

[Source checkpoint](https://github.com/Ganzzis/luci-app-family-control/tree/v0.1.0)
