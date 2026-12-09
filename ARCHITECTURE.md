# Architecture decision record (draft)

## Design
- LuCI JS frontend for selection, state, and actions.
- Persistent managed-device configuration in dedicated UCI package `family_control`.
- Minimal privileged backend registered through rpcd/ubus with narrowly scoped ACL.
- firewall4/nftables integration via dedicated files or UCI-managed entries, never replacing the global firewall.
- A local CLI command `family-control unblock-all` to remove only our blocks.
- Separate OpenWrt packages as needed: core and LuCI frontend.
- OpenWrt 25.12 uses APK. Older OpenWrt distributions may need other packaging.

## Critical validation before coding firewall rules
OpenWrt firewall4's include points and chain names must be verified against a target runtime, including nft syntax validation via `fw4 check`. MAC-based filtering is effective only where the packet's ingress MAC is observable; routed/VLAN paths and masquerading can change behavior. Prefer a supported fw4 mechanism if validated. nftable edits must not rely on arbitrary global chain flushes.

## Implementation constraints
No unconditional install scripts piped from a mutable branch into a root shell. Release artifacts should be versioned and checksummed. Do not promise universal compatibility before testing on a target device.
