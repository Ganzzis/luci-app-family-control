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
