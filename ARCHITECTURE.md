# Family Control

## Discovery and local administration

LuCI uses its existing authentication and a dedicated rpcd ACL. Read access covers status and discovery. Write access covers enrollment, per-device blocks, removal and emergency recovery. The installed version comes from an SDK-generated file. The RPC object validates parameter types. The privileged CLI validates action names, argument counts, unicast MAC addresses, aliases, icon identifiers and durations. Icons are bundled with the package. The UI displays names and addresses as text.

Discovery combines IPv4 ARP and IPv6 neighbor entries on the devices firewall4 renders for zone `lan` with leases from the first dnsmasq instance. Entries merge by normalized MAC. For reachable neighbors, LuCI shows when the kernel last confirmed reachability, using the age reported by iproute2. Lease-only and other entries have no timestamp. Discovery is passive and can miss idle devices.

Enrollment writes named device sections to `/etc/config/family_control`. The router retains aliases and block preferences across boot and package upgrades. The CLI serializes operations with `flock` and uses a private UCI staging directory. A block request checks and applies the complete nft transaction, then commits UCI. A failed commit triggers restoration from the saved policy. At boot and on interface events the service rebuilds the active policy from UCI. Device removal stages deletion of the entire section and uses the same apply-and-commit sequence, so timer records and active MAC entries disappear together.

## Firewall placement and scope

Family Control owns the `inet family_control` table. Its forward hook uses priority `-1`, ahead of firewall4's filter priority `0` and established/related acceptance. The v0.1.0 drop rule matches Ethernet source MAC and the outgoing interface for routed IPv4 and IPv6. v0.2.0 keeps that rule for indefinite blocks and adds a second rule at the same hook and priority for the MACs in its timed set. Egress interfaces come from the literal `wan_devices` definition in `fw4 print`, including interfaces assigned to `wan` for dual stack. Router input and output and forwarding to LAN interfaces are outside the rule. Router DNS can still answer. The rule drops outgoing packets from the managed MAC, including packets from established connections that traverse the forward hook.

### Early LAN ingress in v0.2.1

Transparent proxies can route prerouting packets to local sockets and bypass forward. Family Control shares the permanent MAC list and timed set with a new `inet` prerouting hook at priority `-151`. It matches the firewall4 LAN devices and checks the original destination before typical mangle marking, DNS redirects, destination NAT and TPROXY. The final drop covers routed IPv4 and IPv6, including existing flows and TCP/UDP without per-port exceptions. The forward rule at `-1` is retained as a WAN backstop.

The service obtains LAN and WAN interfaces from firewall4. It reads kernel-connected prefixes in the main routing table, excludes WAN prefixes, and adds exact addresses assigned to the router. These explicit sets avoid a dependency on the nftables FIB expression. IPv4 limited broadcast and link-local multicast and IPv6 link-local unicast and multicast remain available. This preserves local DNS, DHCP and NDP on the stock LAN. ARP stays outside the inet hook. The policy does not infer reachability of routed, non-connected subnets or prevent an explicitly reachable LAN service from relaying traffic. Changes to trusted LAN topology require the existing interface-event reconcile or a manual service reload.

The block uses the existing checked, atomic table replacement and emergency removal. A failed inspection preserves the last applied table on a failed user mutation. Reconcile uses the existing fail-open recovery path when topology is unavailable or flow offload makes enforcement untrustworthy. The separate table leaves third-party policy and firewall4 untouched.

Each change validates its transaction with `nft -c` and then applies it atomically. Ordinary firewall4 reloads replace `inet fw4` and leave this separate table in place. If WAN zone membership changes without an interface event, reload the Family Control service to reconcile it. A global nftables flush also requires service reconciliation. The status view compares the active table's policy fingerprint with the desired configuration.

Family Control refuses to apply nonempty block lists with software or hardware flow offloading enabled. A flowtable can bypass the forward hook. The UI reports an error if offloading is detected while blocks are saved. The service never edits offloading settings. Scoped enforcement assumes stock firewall4, a `wan` zone with explicit devices, and a visible Ethernet source MAC. A randomized MAC, routing through another gateway, a local or alternate-zone tunnel, bridged traffic and mobile data can bypass the control. Third-party acceleration is outside the tested scope.

## Timed blocks

OpenWrt stores the device icon and optional timer fields in its existing UCI device section. Devices from v0.1.0 keep their names and block flags. A block without timer fields is indefinite. The rest of the firewall configuration stays under firewall4.

For timed blocks, the application gives the MAC element an nftables timeout. The kernel stops matching it after that timeout, including when LuCI is closed. Later rule updates use the remaining interval instead of restarting the original duration. Expired records remain inert in UCI until the device's policy changes. This avoids a flash write on every expiration.

A timer runs against kernel uptime in the boot that created it. The stock OpenWrt NTP hotplug event establishes an in-memory clock reference and records absolute deadlines for timers created before synchronization. On reboot, previously synchronized deadlines wait for a new NTP reference. An unexpired timer resumes for its remaining interval. An expired timer stays clear. If a timer was created and rebooted before the clock ever synchronized, there is no reliable wall-clock deadline, so access remains on. Without the stock NTP event, new timers can still run in the current boot. The maximum custom duration is seven days.

## Recovery and package lifecycle

The local root command `family-control unblock-all` deletes the owned table immediately and clears all saved block flags and timer fields, preserving device names and icons. It clears the active table even if the configuration cannot be read. In that case the command reports the persistence error. Stopping the service removes the table and suspends policy application until the service is started. Removal uses the same cleanup before the package files are deleted. The package declares its dedicated UCI file as an APK conffile. Back it up if you intend to retain enrollment across removal and reinstall. Before downgrading to v0.1.0, use Unblock all to clear timer records. The old version interprets their saved block flags as indefinite.

The package writes no firewall UCI configuration. Package scripts use OpenWrt's service lifecycle and reload rpcd to register or remove the app's RPC object. The locally built APKs and checksums are test artifacts.

## Upstream references

- [OpenWrt 25.12.6 mt7622 SDK and release artifacts](https://downloads.openwrt.org/releases/25.12.6/targets/mediatek/mt7622/)
- [Redmi AX6S target definition](https://github.com/openwrt/openwrt/blob/v25.12.6/target/linux/mediatek/image/mt7622.mk)
- [firewall4 ruleset template](https://github.com/openwrt/firewall4/blob/master/root/usr/share/firewall4/templates/ruleset.uc)
- [OpenWrt APK package lifecycle](https://github.com/openwrt/openwrt/blob/v25.12.6/include/package-pack.mk)
- [LuCI package and translation conventions](https://github.com/openwrt/luci/blob/openwrt-25.12/luci.mk)

## Optional Telegram integration in v0.3.0

The add-on registers a separate rpcd object. Only the local LuCI write ACL can configure it. The procd worker runs as fctg, with a native ubus ACL restricted to the worker method on that object. The service uses stock ucode and curl. HTTPS long polling has no listener. The credential is a mode 0600 file readable by fctg under a root-owned directory. The worker passes curl its URL on stdin, disables curlrc and redirects, and stages bounded JSON in a private RAM directory. Diagnostic responses use fixed categories. The worker is trusted to relay Telegram identities, so compromise of this account could exercise the allowed controls. It has no grant to enroll devices, change administrator configuration or submit shell commands.

The root broker serializes pairing, revocation, replay checks and mutations. It validates private chat and user IDs, scopes each keyboard to one admin and a random session, and consumes the keyboard before dispatch. It invokes only the existing CLI with fixed verbs and checked arguments. LuCI and the broker share the CLI flock and UCI transaction. Concurrent writes are serialized, with the last successful command winning. A stale snapshot prompts a new choice. The broker reads status again after writes. No change to fw4, nftables, proxy, DNS, NTP or timers is required.

Only configuration changes and the existing device policy use persistent storage. The update cursor, pairing challenge and current keyboards live in RAM. At startup and after transport errors the worker discards queued updates with a negative offset, invalidates old keyboards and never retries a mutation automatically. This deliberately sacrifices queued commands for safety. Telegram receives aliases and IPs only for managed devices. See the [operator guide](docs/TELEGRAM_BOT.md) and [Bot API](https://core.telegram.org/bots/api#getupdates).
