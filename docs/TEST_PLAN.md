# MVP hardware validation

This checklist must be completed before publishing an install one-liner.

1. Verify model, firmware release, architecture, LuCI, firewall4 and APK.
2. Export firewall config to a private backup; do not commit network identifiers.
3. Confirm RPC permissions and input validation, including malformed MAC addresses.
4. Identify a separate test device (not the administrator's current management device).
5. Block IPv4 and IPv6 WAN egress. Check DNS and existing sessions.
6. Confirm other devices and access to LuCI stay operational.
7. Unblock, reload firewall, reboot and recheck persistence.
8. Check changed/private MAC, VLANs, VPN egress and flow-offloading modes.
9. Uninstall; verify other firewall and VPN settings remain unchanged.
10. Test UI with Safari on a small iPhone screen.

Record outcomes and explicit untested cases in the PR.

## Before the hardware run

GitHub Actions builds the application and Russian translation APKs with the OpenWrt 25.12.6 mt7622 SDK and publishes the pair and `SHA256SUMS` as a workflow artifact. Verify the artifact checksums and confirm the router model and package architecture. Keep a second local administration device and a root shell available.

Run `fw4 check` with the router's existing firewall settings before testing. Compare firewall configuration before and after the lifecycle checks. On upgrade, verify that aliases and block flags persist. On removal, verify that the package's table disappears and the existing fw4 table still enforces the router's policy.

For emergency recovery on the test router, run `family-control unblock-all` in the local root shell. Confirm that the owned table disappears immediately and that the blocks stay cleared after a reboot. If using a custom WAN zone or third-party accelerator, record it separately from the stock configuration.

## v0.2.0 on hardware

1. While using v0.1.0, record the names and block state of two synthetic or test devices. Update to the v0.2.0 test packages and confirm both entries and policies are present. Set a distinct icon for each.
2. On iPhone Safari, check both LuCI themes and portrait layout. Search by name, IPv4, IPv6 and MAC. Verify that technical data are collapsed initially and that managed devices appear first.
3. Check all duration presets, a one-minute custom block and an indefinite block. Close LuCI before the minute expires and independently verify internet access returns. The test should cover both IPv4 and IPv6.
4. Reboot during a timed block with stock NTP enabled. Confirm the original expiry resumes after clock synchronization. Repeat with a block that expires during reboot and confirm it stays clear. Repeat once with WAN/NTP offline and confirm a saved timer waits for synchronized time.
5. Apply an indefinite and a timed block, then use Unblock all. Verify both devices recover immediately and stay unblocked after reboot. Remove the package during a timed block and confirm the Family Control table disappears while the existing firewall rules remain.

## v0.2.1 with the existing transparent proxy

1. Save a private configuration backup and verify that a second local administration device has root SSH access. Record firmware, target, proxy version, mode and flow offloading. Keep the existing proxy settings for the comparison.
2. On the spare Wi-Fi client, turn off cellular data. Confirm its current associated MAC and verify IPv4 and IPv6 connectivity, browser loading, fresh Telegram transfers and uncached YouTube playback with the client unblocked.
3. Start fresh network activity and leave some connections active. Apply an indefinite block. Confirm fresh requests and active sessions stop transferring, including UDP/443 where used. Check that the selected client can still reach LuCI and local services, reconnect to Wi-Fi and renew its address. Confirm another client still has internet access.
4. Restore access and confirm fresh traffic returns. Repeat with a short timed block and close LuCI. Test expiry, reload and a router reboot with clock synchronization. Try removing a blocked test device and confirm it regains access while another selected client remains blocked.
5. Exercise emergency recovery from the second administration device. Verify existing proxy and firewall settings after package removal, and use the [rollback instructions](INSTALLATION.md#roll-back-to-v020) if needed. Record outcomes without private device identifiers or addresses.
6. On iPhone Safari, test theme switching, menu controls, long names, the inline duration panel and the numeric keyboard. The automated WebKit result is a separate lab result.

## v0.3.0 on AX6S

Use [the Telegram test guide](TELEGRAM_BOT.md) and a dedicated private bot. Keep tokens, messages, pairing codes and device data out of reports.

1. Back up the v0.2.1 UCI file. Upgrade without the bot, verify local control and enrollments, then install the add-on. Confirm no polling until enabled. Verify the fctg process identity and the absence of the credential from process arguments and logs locally.
2. Exercise a rejected token, a correct token, a group, an unpaired private account, an expired code and two valid administrators. Revoke one while its menu is open. Verify no information or control from the revoked menu.
3. For each duration, permanent block, early cancellation and confirmed emergency recovery, check LuCI after refresh and Telegram via /status. Exercise IPv4 and IPv6 with the existing TPROXY setup. Reboot during a timer and check access after time sync.
4. Interrupt router connectivity while leaving LAN control available. Queue a callback, reconnect and verify it was discarded. Confirm polling resumes. Disable Telegram and reboot. Remove the add-on and confirm local settings and rules survive. Verify rollback to the signed pair.
