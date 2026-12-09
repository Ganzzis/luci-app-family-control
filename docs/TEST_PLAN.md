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
