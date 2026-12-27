## v0.3.0 • Telegram test build

[Draft PR #6](https://github.com/Ganzzis/luci-app-family-control/pull/6) targets main from dev/v0.3.0-telegram. The published v0.2.1 remains stable. No installer, signed release, core CLI, UCI schema or firewall changes.

[CI 52181494175](https://github.com/Ganzzis/luci-app-family-control/actions/runs/52181494175) passed test, sdk and ui for f3df6c582ac592212d61ed1318374b72e7cef4a9. The 25.12.6 mediatek/mt7622 SDK produced three 0.3.0-r1 APKs. Use the exact test build below, with the [operator guide](docs/TELEGRAM_BOT.md).

- [APK archive and SHA256SUMS](https://github.com/Ganzzis/luci-app-family-control/actions/runs/52181494175/artifacts/18004887271). GitHub archive SHA-256 `1b6bce5b116d28c62ff3fc3de6453e8eb0b726e04bce14c09a8306988e3caa77`. Test files have no production signature.
- [LuCI screenshots](https://github.com/Ganzzis/luci-app-family-control/actions/runs/52181494175/artifacts/18004927465). Chromium and WebKit exercised light and dark themes at 320, 360, 390, 430, 768 and 1440 px. The WebKit captures show setup without credentials.
- OpenWrt 25.12.6 userspace passed broker, authorization, pairing, replay, stale controls, preset/custom timers, local RPC synchronization, mocked transport failures, rate limits, revocation, restart, upgrade from the v0.2.0 fixture and separate add-on removal. CI also passed IPv4/IPv6, transparent proxy, firewall, installer and bootstrap regressions.
- A separate offline run used a mock procd ubus service and curl responses. The fctg account could call worker but could not read info. Pairing, list display and editing the original message ID passed. The broker serializes changes through the existing CLI. Restart discards pending updates and keyboards. Refresh the dashboard or use /status to read changes from another client.

Hardware and real Telegram remain unverified for this version. The owner's v0.2.1 AX6S results on 25.12.5 and 25.12.6 apply only to that release. Direct upgrade from the signed v0.2.1 pair, real procd reboot, iPhone Safari, network loss with Forkop active and downgrade to v0.2.1 are on the [hardware checklist](docs/TEST_PLAN.md#v030-on-ax6s).

## v0.2.1 release preparation

The public-distribution hardening PR pins all Actions in its workflows by full commit SHA, removes persisted checkout credentials and documents the GitHub-side retirement of the one-off write-enabled upload workflow. The OpenWrt 25.12.6 SDK built the next revision `0.2.1-r2`, and extraction in OpenWrt 25.12.5 verified the exact MIT license inside each APK. The bootstrap verifier tests use disposable keys and check rejection of a wrong key, altered record, changed license and mismatched embedded key. License attachment, independent key and digest distribution, and confirmation of private reporting remain owner steps. [Publication checklist](docs/PUBLICATION_CHECKLIST.md#v021-owner-checklist)

The durable public key and both signed manifests are in `release/v0.2.1/`. The OpenWrt 25.12.5 verifier checked fingerprint `ac6081f1e2a7f7ab`, both signatures, and both main and RU APKs for v0.2.1 and v0.2.0 against the signed manifests and the original CI checksums. Both original archive digests matched GitHub metadata. The final installer contains the durable key and passed its digest check and help smoke test. The [GitHub Actions job](https://github.com/Ganzzis/luci-app-family-control/actions/runs/48601071656/job/149347382039) repeated these checks and uploaded the [final signed release bundle](https://github.com/Ganzzis/luci-app-family-control/actions/runs/48601071656/artifacts/16430684221). Its downloaded contents matched the independently verified local bundle byte for byte. PR #3 remains a draft and the repository is private.

The production-key bootstrap and original signed APKs passed clean install, repeat install, migration from manually installed v0.2.0, rollback, preserved device settings and uninstall on OpenWrt 25.12.5 x86_64 userspace. The fixture emulated mediatek/mt7622 identification and served GitHub assets locally. It rejected a tampered manifest, corrupt or missing APKs, an unsupported platform and firmware, low disk space, interrupted downloads, a busy lock and a dependency failure. The bootstrap was exercised in this fixture. Physical hardware acceptance below refers to the application.

The owner reports successful physical acceptance on Redmi AX6S, OpenWrt 25.12.5, Linux 6.12.94, with Forkop and iPhone Safari, including upgrade, timers, local access, device removal and reboot persistence. Earlier stand tests below describe the previous candidate. The installer passed an OpenWrt 25.12.5 x86_64 container lifecycle with signed fixture manifests and the genuine v0.2.0 and v0.2.1 APK pairs. Coverage includes repeat install, upgrade, migration without a local APK cache, settings, rollback, removal, invalid signatures, interrupted and corrupt downloads, unsupported platform/release, disk space, dependency failure and concurrent installer locking. The CI SDK job repeats the fixture. OpenWrt 25.12.6 also passed clean installation using a generated bootstrap with its test public key embedded. The owner approved publication with the existing author metadata after successful CI. [Signing procedure](docs/RELEASE_SIGNING.md)

# Development status

## v0.2.1-r1 test candidate

Stage 0 saved the v0.2.0 baseline and created the [resumable handoff](HANDOFF.md). Local static checks passed. The reported transparent-proxy bypass is the first implementation stage. See the handoff for design, documentation and verification stages.

Stage 1a added early LAN ingress filtering and kept the WAN forward backstop. Static checks, real IPv4/IPv6 packet tests in isolated Linux namespaces, and the OpenWrt 25.12.6 userspace RPC/timer fixture passed. Stage 1b passed real TPROXY, policy routing, DNS redirect and IPv4/IPv6 packet tests in a QEMU Linux 6.12.117 guest. It reproduced the v0.2.0 bypass as a control, then verified drops before interception for new and established TCP/UDP, including UDP/443, and allowed local services, other clients, timed expiry and recovery. Physical verification with Forkop remains pending.

Stage 2 added transactional per-device removal and a packaged version field. The isolated mt7622 APK build and OpenWrt 25.12.6 userspace lifecycle test passed, including upgrade from v0.2.0, rejected writes, removal of an active timed block, preservation of a second device, cleanup after the last block and package removal.

Stage 4 prepared open-source documentation and the future optional Telegram design. The preliminary audit checked links, issue forms, synthetic fixtures, screenshot metadata, and common credential patterns in reachable Git text. Contributor metadata still requires review before public visibility. See the [publication checklist](docs/PUBLICATION_CHECKLIST.md).

Stage 3a completed the standalone synthetic prototype. Chromium and WebKit passed the requested viewport and theme matrix and interaction checks. [Prototype screenshots](docs/screenshots/v0.2.1/README.md) are ready for comparison with the LuCI implementation in stage 3c. Stage 3b saved the local SVG assets, bilingual LuCI redesign, inline duration controls and device removal UI. Static checks and the SDK package build passed. Stage 3c passed the full installed LuCI matrix in Chromium and WebKit on an OpenWrt 25.12.5 container, with long names, a 53-entry list, focus and touch emulation, safe editing, removal and timers. [Twenty-four comparison screenshots](docs/screenshots/v0.2.1/README.md) cover both prototype and LuCI. Native iPhone Safari and keyboard behavior still require hardware testing.

Stage 5 rebuilt the main and Russian APKs with the OpenWrt 25.12.6 SDK for `mediatek/mt7622` and verified both entries in `SHA256SUMS`. The final packages passed upgrade from v0.2.0 and removal on OpenWrt 25.12.5 and 25.12.6 x86_64 userspace. Chromium and WebKit passed the installed matrix again. [Draft PR #3 checks and CI artifacts](https://github.com/Ganzzis/luci-app-family-control/pull/3/checks) track the current branch.

The [physical validation checklist](docs/TEST_PLAN.md#v021-with-the-existing-transparent-proxy) remains open for Redmi AX6S with Forkop and physical iPhone Safari. This is a staging build. Review the [publication checklist](docs/PUBLICATION_CHECKLIST.md) before public visibility.

## v0.2.0 baseline

**v0.2.0-r1** is a test build for OpenWrt 25.12.x, initially Redmi Router AX6S (`mediatek/mt7622`, `aarch64_cortex-a53`). The v0.1.0 source is preserved at [tag v0.1.0](https://github.com/Ganzzis/luci-app-family-control/tree/v0.1.0). The user reports that v0.1.0 installed on a physical Redmi AX6S running OpenWrt 25.12.5 and blocked internet access for a Xiaomi 15.

## Implemented

- Redesigned LuCI dashboard with local icons, dark and light themes, English and Russian, device statistics, search by name/IP/MAC and separately collapsible device details and discovery.
- Existing enrollments and permanent block flags carry forward. Device names and icons are editable.
- Timed blocks with 15-minute, 30-minute, one-hour and two-hour presets, custom duration from one minute to seven days, indefinite mode and a countdown. Unblock all also cancels timers.
- Native nftables timeout on the timed MAC set. The established v0.1.0 MAC rule remains in place for indefinite blocks. See [architecture](ARCHITECTURE.md) for boot behavior and firewall scope.

## Verification

| Check | Result |
| --- | --- |
| Syntax, translation completeness and privileged input handling | Passed |
| Real nftables in an isolated Linux network | Passed IPv4 and IPv6 indefinite and timed blocks, other-client isolation, kernel expiry without LuCI, and preservation of the firewall4 table |
| OpenWrt 25.12.5 and 25.12.6 x86_64 userspace | Passed v0.1.0 → v0.2.0 upgrade, existing alias and block preservation, icon and duration validation, simulated reboot before and after expiry, unblock-all and removal. Local containers used real nftables for app rules and omitted the unsupported stock reject expressions from their firewall fixture. |
| LuCI in Chromium and WebKit on OpenWrt 25.12.5 userspace | Passed at 360, 390, 768 and 1440 px in both themes. Search, editing, timer expiry and emergency recovery were exercised. [Screenshots](docs/screenshots/README.md) |
| OpenWrt 25.12.6 SDK for mediatek/mt7622 | Main and Russian APKs built with `SHA256SUMS`. |
| Physical Redmi AX6S and physical iPhone Safari on v0.2.0 | Pending. See [hardware checklist](docs/TEST_PLAN.md). |

## Operational limits

After a reboot, timed blocks with saved wall-clock deadlines wait for the stock OpenWrt NTP synchronization event. Blocks that expired while the router was off stay clear. Timed blocks created before synchronization run in the current boot and get a persistent deadline on synchronization. Permanent blocks continue to use the v0.1.0 behavior.

MAC randomization, gateways outside the configured WAN zone and acceleration that bypasses firewall processing remain outside the filtering scope.
