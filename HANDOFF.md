## v0.3.0 • dev/v0.3.0-telegram

Draft PR #6. Tests/check.sh, mock OpenWrt 25.12.6 and local Chromium layout smoke (320–1440) passed. SDK lifecycle exposed a timer snapshot race. Compare UCI revision and state rather than a recalculated timestamp. CI now runs via pull_request. Next check SDK/lifecycle, Chromium and WebKit jobs and artifacts. Hardware, real credentials and Forkop still pending. See docs/TELEGRAM_BOT.md for installation and recovery.

## v0.3.0 • dev/v0.3.0-telegram

OpenWrt 25.12.6 offline mock passed broker and polling tests. Unprivileged ubus ACL denied info and allowed worker. Earlier SDK built three APKs but removal test still had Telegram installed. CI now removes it first and checks the core, plus runs the bot against the actual CLI. Await CI, finish docs and PR.

## v0.3.0 • dev/v0.3.0-telegram

Added bilingual LuCI Telegram settings and screenshot matrix. tests/check.sh passed. First branch CI test job passed including TPROXY. SDK and browsers pending. Next run offline Telegram fixtures on OpenWrt, verify package lifecycle and update documentation.

## v0.3.0 • dev/v0.3.0-telegram

v0.2.1 is public. Optional procd worker and serialized broker use the existing CLI. Static checks and OpenWrt 25.12.6 offline rpcd smoke passed (save, mode 0600, network failure). Next check Actions SDK, implement LuCI, mock tests and docs. No physical v0.3 test or release.

# Archived v0.2.1 checkpoint

Tag `v0.2.1` and its 12 existing release attachments are preserved. The repository is private. Post-audit changes are in [draft PR #4](https://github.com/Ganzzis/luci-app-family-control/pull/4) from `security/v0.2.1-publication`. GitHub reports the dedicated upload workflow as `disabled_manually`. The next package revision, `0.2.1-r2`, is for CI and carries the complete MIT notice in both APKs. The original signed APKs are still `0.2.1-r1`. Resume from the [owner checklist](docs/PUBLICATION_CHECKLIST.md#v021-owner-checklist), the current draft checks and the latest commits. The bootstrap record is prepared for offline signing, and private vulnerability reporting is awaiting owner confirmation.

The maintainer supplied the durable usign public key and detached signatures for the v0.2.1 release and the v0.2.0 recovery pair. All five public input files are tracked under `release/v0.2.1/`. The release-bundle verifier passed locally in OpenWrt 25.12.5 with both original GitHub Actions archives. The ZIP digests matched GitHub's artifact metadata, usign verified both signatures and key fingerprint `ac6081f1e2a7f7ab`, and all four APKs matched the signed hashes and the CI checksums. The production bootstrap SHA-256 is `c4a798a9737e8bd5020cccd2cb2e29ca2adba9be179c7c7183dbb59ee46d08b6`.

The [signed-bundle verification job](https://github.com/Ganzzis/luci-app-family-control/actions/runs/48601071656/job/149347382039) verified all four APKs and uploaded the [final bundle](https://github.com/Ganzzis/luci-app-family-control/actions/runs/48601071656/artifacts/16430684221). The downloaded bundle ZIP matched GitHub's SHA-256 `f82ebf619ea5948cfb2bce311981aa6cbab4faae672fb70bda6d28bdd43dfb97`, and every extracted file matched the locally verified bundle. Use that artifact for the next publication step. To regenerate it independently, download the [candidate artifact](https://github.com/Ganzzis/luci-app-family-control/actions/runs/48592624069/artifacts/16427587500) and [baseline artifact](https://github.com/Ganzzis/luci-app-family-control/actions/runs/48400972104/artifacts/16332942782). Compare both ZIP digests with GitHub artifact metadata, unpack to separate directories, then run `sh scripts/verify-release-bundle.sh release/v0.2.1 <candidate-dir> <baseline-dir> <output-dir>` with usign available. Keep both original APK pairs. The repository is private and no publication was performed. The owner approved existing author metadata and a public visibility change after successful CI. The previous visibility request received HTTP 403, so verify repository access before any separately requested publication step.

The owner reports all physical v0.2.1-r1 acceptance tests passed on Redmi AX6S, OpenWrt 25.12.5, Linux 6.12.94, with Forkop active and iPhone Safari. PR #3 remains the release branch. The installer is a new release prerequisite. Start with the latest commits and this file.

The installer checkpoint implements an APK path with usign verification against an independently provisioned key, exact signed target and architecture, SHA-256, local paired installation, backup and rollback. A signed migration manifest is required for v0.2.0 packages that were installed manually. The OpenWrt 25.12.5 and 25.12.6 fixtures passed the lifecycle and failure tests with a disposable signing key. The 25.12.6 fixture also installed from a bootstrap with the test public key embedded, then upgraded and rolled back. Run `tests/installer.sh` in the OpenWrt container with baseline APKs at `/baseline` and candidate APKs at `/candidate`, or check the SDK job on PR #3. The [signing procedure](docs/RELEASE_SIGNING.md) describes the trust and asset requirements. Keep v0.3.0 and v0.4.0 work after v0.2.1.

# Family Control v0.2.1 handoff

## Resume here

Start with this file, [development status](DEVELOPMENT_STATUS.md), [architecture](ARCHITECTURE.md), `AGENTS.md` and `git log -8 --oneline`. Use `dev/v0.2.1` in `Ganzzis/luci-app-family-control`. Fetch and verify the working tree before changing it. The previous checkpoint is tag `v0.2.0` at `7001596158563a4ca471ceaba7d799763c668bee`, with [CI and APKs](https://github.com/Ganzzis/luci-app-family-control/actions/runs/48400972104). The development baseline is [PR #2](https://github.com/Ganzzis/luci-app-family-control/pull/2). The v0.2.1 work is in [draft PR #3](https://github.com/Ganzzis/luci-app-family-control/pull/3). Merge to `main` requires user hardware testing and approval. Leave repository visibility and releases as they are.

After each completed stage run its focused checks and `tests/check.sh`, record results here and in `DEVELOPMENT_STATUS.md`, commit and push. Record design rationale in `ARCHITECTURE.md` or a linked design document. On interruption, resume the first incomplete stage from the remote branch. Inspect any uncommitted work before resuming so unfinished changes can be preserved and validated. Running processes and scratch artifacts are optional.

## Stages

| Stage | State | Scope and acceptance |
| --- | --- | --- |
| 0. Baseline | Complete | v0.2.0 preserved. Branch and handoff established. |
| 1a. Early ingress implementation | Complete | Installed the `-151` hook with computed connected routes and router addresses. Local real nftables and OpenWrt userspace tests passed. |
| 1b. Transparent proxy regression | Complete on laboratory kernel | Block managed MACs before mangle, DNS redirect and TPROXY in prerouting. Dynamically spare local destinations and DHCP, ARP and NDP. Retain both block modes, offload safeguards, local recovery and atomic reconfiguration. Test IPv4 and IPv6 TCP, UDP/QUIC transport, established sessions, a real DNS redirect and TPROXY with policy routing. |
| 2. Device removal | Complete | Scoped LuCI/write RPC operation with strict MAC validation. Atomically remove enrollment and its active rule, retain the prior effective state if renewal fails, test compatibility across upgrade and uninstall. |
| 3a. Standalone design reference | Complete | HTML/CSS/JS with synthetic data, browser checks and twelve screenshots. |
| 3b. LuCI UI implementation | Complete | Source and package build passed. |
| 3c. LuCI matrix and comparison | Complete | Isolated graphite/light palette with blue #315BDB, green #22C55E and red #EF4444, local line SVG icons, 12–16 px radii, 4/8/12/16/24 px spacing. Shield, brand/subtitle and theme control, three statistics, managed cards above compact discovery. Independent two-column desktop cards and one-column mobile, IPv4 on cards, technical details, overflow actions, access switch and full-width button. Inline two-column duration picker with 15/30/60/120 minutes, custom 1 minute to 7 days and indefinite. Display countdown and estimated recovery, and only show success after RPC confirmation. Footer with recovery, version and transient notifications. Prototype in `design/`. Capture real UI and prototype at 320/360/390/430/768/1440 px in both themes. Chromium and WebKit checks include long names, lists, focus, expansion and mobile controls. |
| 4. Public project preparation | Complete for the draft | EN/RU READMEs, ROADMAP, CHANGELOG, SECURITY, CONTRIBUTING, support limits, safe install/uninstall/rollback and recovery, issue templates, licenses and personal-data audit. Separate design document for optional on-router Telegram Bot API long polling, auth on every update/callback, secure onboarding/token storage/TLS, rate/dedup controls and shared backend. No bot runtime or installer in v0.2.1. Roadmap covers schedules/groups v0.3.0, Telegram v0.4.0, installer/rollback v0.5.0 and public v1.0.0. |
| 5. Candidate verification | Local checks complete | Build application and RU APKs v0.2.1-r1 for mediatek/mt7622 plus SHA256SUMS. Test upgrade from v0.2.0 and removal. Finish CI and draft PR, provide synthetic screenshots and precise hardware test checklist. |

## Continue from the candidate

The tested code revision is `63718dd`. Later documentation checkpoints use that code. For a fresh checkout, fetch `origin` with tags and check out `dev/v0.2.1`; inspect `git status -sb` and `git log -8 --oneline` before editing. The stable source checkpoints are `v0.1.0` and `v0.2.0`.

Review the [latest PR checks](https://github.com/Ganzzis/luci-app-family-control/pull/3/checks). A successful workflow publishes `family-control-mt7622-apks` and comparison images. Use the checksums shipped with that run. Local verification of both release APKs, upgrade from v0.2.0 and removal passed on OpenWrt 25.12.5 and 25.12.6 userspace. The final installed LuCI matrix passed again. The local shared kernel needed a reduced stock-firewall fixture, while CI exercises stock firewall4. Real TPROXY ran in a disposable QEMU guest as recorded below.

If the latest checks are green, resume at the [physical checklist](docs/TEST_PLAN.md#v021-with-the-existing-transparent-proxy). No further code is planned unless a test finds a defect. Record the exact hardware, firmware, proxy and browser coverage when results arrive. Review [publication gates](docs/PUBLICATION_CHECKLIST.md) before any repository visibility or release action.

## Baseline and known issues

The user reproduced a bypass on physical Redmi AX6S, OpenWrt 25.12.5 and Forkop. Xiaomi 15 had cellular data disabled. Browser traffic stopped but Telegram and YouTube continued. The v0.2.0 chain runs in forward at priority -1, after Forkop's prerouting mangle -149, DNS redirect -101 and TPROXY -100. Locally redirected traffic does not traverse forward. Treat this as a user report. The synthetic proxy tests and the physical retest are separate confirmation steps.

v0.2.0 shipped timed nft sets, passive discovery, UCI migration, scoped RPC ACLs and Chromium/WebKit tests. Only v0.1.0 had successful physical validation before the bypass report. Safari on iPhone still requires hardware validation.

## Latest saved implementation

Stage 2 adds transactional device removal and package version reporting. The mt7622 SDK build and OpenWrt 25.12.6 upgrade from v0.2.0 passed. The fixture verifies invalid and unknown MAC rejection, preservation after a refused offload mutation, selective removal of a timed block, cleanup of the last blocked device, and APK removal.

Stage 1a adds the pre-proxy packet path and retains the forward WAN backstop. `tests/check.sh`, the Docker-isolated real `tests/firewall.sh` data path, and the OpenWrt 25.12.6 userspace RPC/timer fixture passed. The production hook avoids the FIB expression by populating explicit router-address and local-prefix sets. See [architecture](ARCHITECTURE.md#early-lan-ingress-in-v021). Stage 1b passed real TPROXY and DNS redirect on a disposable QEMU Debian Linux 6.12.117 kernel with Alpine userspace. The fixture reproduced the old forward-only bypass, verified marked policy routing and early drops, and preserved router, LAN, resolver, peer and DHCP access. Its UDP/443 cases verify the QUIC transport path. Hardware verification with Forkop remains pending.

Stage 4 prepared bilingual documentation, the roadmap, changelog, security and contribution policies, issue forms, local recovery and rollback instructions, and an opt-in Telegram architecture. Local links and anchors, forms, synthetic fixture data and the preliminary Git secret-pattern scan were checked. [Publication checklist](docs/PUBLICATION_CHECKLIST.md) records the metadata review still required before public visibility.

Stage 3a delivered the standalone [design](design/) and [prototype images](docs/screenshots/v0.2.1/README.md). `node tests/prototype.cjs` passed in Chromium and WebKit at 320, 360, 390, 430, 768 and 1440 pixels in both themes. The suite also checked touch at 320 px, focus, numeric input sizing, validation, independent card heights, IP/MAC/name search, details and recovery. Stage 3b saved the corresponding LuCI view with the new design, local SVGs, isolated styles, transactional controls, inline duration panel, and English/Russian strings. Static checks and both SDK packages passed. Stage 3c passed the same six-width and two-theme matrix on the packaged LuCI view in Chromium and WebKit on an OpenWrt 25.12.5 container. The suite covered 53-entry lists, long names, name/IP/MAC filters, theme isolation, independent card heights, touch and numeric-input emulation, rename, icon selection, removal, timer expiry and emergency recovery. The [comparison table](docs/screenshots/v0.2.1/README.md) contains 24 synthetic screenshots. Physical iPhone Safari and the native iOS keyboard remain untested.

## Repeatable checks

- `tests/check.sh` validates scripts, JSON, translations and privileged inputs.
- `sudo unshare --net tests/firewall.sh` runs the basic packet-path test in a disposable network namespace. On a disposable Linux host with Python 3.12+, load `nft_tproxy`, `nft_redir` and `nft_chain_nat`, then run `sudo tests/proxy.sh` for the real transparent proxy regression. The Cloud container kernel lacks these modules. CI uses its host kernel, and the local test used a disposable QEMU guest.
- `scripts/build-sdk.sh <fresh-sdk> <artifact-dir>` builds both APKs. Use the SDK URL and digest in `.github/workflows/ci.yml`.
- The same workflow documents the disposable OpenWrt rootfs, APK lifecycle commands and browser fixture. Verify both jobs and the screenshot job on the current commit.
- Only use synthetic addresses, device names and credentials in fixtures and screenshots. Keep machine-specific artifacts under the workspace's `work/` directory.
