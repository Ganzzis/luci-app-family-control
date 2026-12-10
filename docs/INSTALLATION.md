# Staging installation and recovery

For GitHub Release v0.2.1, follow the [bootstrap verification instructions](RELEASE_SIGNING.md#verify-the-v021-bootstrap-independently) before running the installer as root. The current APKs are covered by the [full MIT notice](../LICENSE). Keep that notice with the APKs when passing them on. The steps below cover test builds from CI.

## Platform and network limits

| Environment | Scope |
| --- | --- |
| OpenWrt 25.12.x with APK, LuCI and firewall4 | Build series and runtime prerequisites. The workflow pins the 25.12.6 SDK for `mediatek/mt7622`. |
| Xiaomi Redmi Router AX6S (`mediatek/mt7622`, `aarch64_cortex-a53`) | Initial hardware target. Report physical results for the exact build, topology and firmware in the [development status](../DEVELOPMENT_STATUS.md). |
| OpenWrt x86_64 fixtures | Used for lab checks. See the exact tested matrix in the [development status](../DEVELOPMENT_STATUS.md). |
| Other targets, releases or package managers | Compatibility needs separate verification. |

The filter expects the router to see each client's original Ethernet source MAC. Private MAC rotation, alternate gateways, mobile data, bridge-only paths and local proxies that relay traffic outside the observed path can evade this boundary. Flow offloading can bypass nftables hooks. Keep an independent management device and confirm actual behavior in your topology. Review the current [firewall scope](../ARCHITECTURE.md#firewall-placement-and-scope).

## Before installation

1. Use a disposable or isolated OpenWrt router for the candidate. Confirm the firmware and target in LuCI or with `ubus call system board`. Confirm that APK, firewall4 and LuCI are available.
2. Keep a second administrative device connected to the LAN with a working local SSH login. Export an OpenWrt backup and separately save `/etc/config/family_control` if it exists. Store backups privately.
3. Choose a completed CI run for the commit being tested. Download the main APK, optional Russian translation APK and `SHA256SUMS` from its `family-control-mt7622-apks` artifact. Confirm the branch, commit and version with the maintainer.
4. In the extracted artifact directory, run `sha256sum -c SHA256SUMS`. Both files should report `OK`. The checksums verify the downloaded files against the workflow output. They do not provide an independent package signature.
5. On the router, run `fw4 check` to validate the existing firewall. Keep the existing firewall and proxy configuration available for comparison.

## Install or upgrade

Use **System → Software → Upload Package…** if the local LuCI package manager is installed. Upload the reviewed main APK first. Install the matching `luci-i18n-family-control-ru` APK next if you want Russian. A manual unsigned-package confirmation applies to these reviewed test artifacts only. Keep the router's package trust settings in place.

On upgrade, verify the installed version, existing enrolled devices and their statuses before changing rules. Open the Family Control page from LuCI and exercise one synthetic or spare device. Confirm both IPv4 and IPv6, access to the router and other devices, temporary expiry, and emergency recovery. [Hardware checklist](TEST_PLAN.md)

## Emergency recovery

1. Open a root shell from a trusted LAN management device.
2. Run `family-control unblock-all`. This deletes the package's live nftables table and clears saved restrictions, including timers. Managed names and icons are retained.
3. Confirm access returned. If clearing fails or you need to suspend policy enforcement while investigating, run `/etc/init.d/family-control stop`. Check with `nft list table inet family_control`; an absent table is the expected result after stopping. Clear or restore the saved policy before starting the service again. A service stop alone preserves the saved policy.
4. If the service is already unavailable and the table is still present, inspect it with `nft list table inet family_control` and remove that table alone with `nft delete table inet family_control`. Keep the rest of the firewall running. This manual recovery removes live enforcement and leaves saved settings on disk.

## Remove

Use emergency recovery first and verify restored access. Save `/etc/config/family_control` privately if you want to keep enrollments. Remove the Russian translation in **System → Software** if installed, then remove `luci-app-family-control`. Confirm that the app's table is gone, the `inet fw4` table and any other proxy tables still exist, and `fw4 check` passes. The package manager may retain a locally modified configuration file for reinstall.

## Roll back to v0.2.0

Save a private backup, clear restrictions with Unblock all and verify recovery. Remove the test candidate as above, then install matching APKs from the verified v0.2.0 workflow artifact. Restore a compatible backup only if needed. If a backed-up policy includes blocked devices, review it from the management LAN and confirm the intended policy before starting enforcement. The earlier build retains its original transparent-proxy coverage limits. [v0.2.0 source](https://github.com/Ganzzis/luci-app-family-control/tree/v0.2.0) · [v0.2.0 artifacts](https://github.com/Ganzzis/luci-app-family-control/actions/runs/48400972104)
