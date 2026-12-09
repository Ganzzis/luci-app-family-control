# Agent instructions

You are working in an OpenWrt router-management repository. Routers provide household connectivity, so fail-safe behavior is essential.

- Read SPECIFICATION.md and ARCHITECTURE.md before changes.
- Work in feature branches; submit draft PRs, do not merge without verified checks.
- Every change that touches nftables must document expected chain placement, IPv4/IPv6 behavior, interaction with flow offloading and rollback.
- Prefer OpenWrt APIs and official packaging conventions.
- Add tests for privileged command input validation.
- Never paste secrets, private WAN IPs, real children's device IDs, or home-network credentials into tracked files or CI logs.
- Do not include an installation one-liner until a release is verified.
- Report precisely what was tested versus merely designed.
