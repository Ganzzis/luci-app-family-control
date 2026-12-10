# Family Control

## Discovery and local administration

LuCI uses its existing authentication and a dedicated rpcd ACL. Read access covers status and discovery. Write access covers enrollment, per-device blocks and emergency recovery. The RPC object validates parameter types. The privileged CLI validates action names, argument counts, unicast MAC addresses, aliases, icon identifiers and durations. Icons are bundled with the package. The UI displays names and addresses as text.

Discovery combines IPv4 ARP and IPv6 neighbor entries on the devices firewall4 renders for zone `lan` with leases from the first dnsmasq instance. Entries merge by normalized MAC. For reachable neighbors, LuCI shows when the kernel last confirmed reachability, using the age reported by iproute2. Lease-only and other entries have no timestamp. Discovery is passive and can miss idle devices.

Enrollment writes named device sections to `/etc/config/family_control`. The router retains aliases and block preferences across boot and package upgrades. The CLI serializes operations with `flock` and uses a private UCI staging directory. A block request checks and applies the complete nft transaction, then commits UCI. A failed commit triggers restoration from the saved policy. At boot and on interface events the service rebuilds the active policy from UCI.

## Firewall placement and scope

Family Control owns the `inet family_control` table. Its forward hook uses priority `-1`, ahead of firewall4's filter priority `0` and established/related acceptance. The v0.1.0 drop rule matches Ethernet source MAC and the outgoing interface for routed IPv4 and IPv6. v0.2.0 keeps that rule for indefinite blocks and adds a second rule at the same hook and priority for the MACs in its timed set. Egress interfaces come from the literal `wan_devices` definition in `fw4 print`, including interfaces assigned to `wan` for dual stack. Router input and output and forwarding to LAN interfaces are outside the rule. Router DNS can still answer. The rule drops outgoing packets from the managed MAC, including packets from established connections that traverse the forward hook.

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
