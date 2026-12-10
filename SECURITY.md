# Security policy

Family Control currently distributes test artifacts. See the [development status](DEVELOPMENT_STATUS.md) for verified versions and the [support table](docs/INSTALLATION.md#platform-and-network-limits) for hardware scope.

## Report a security issue

The reporting channel is GitHub Private Vulnerability Reporting. Its availability for this repository has not yet been confirmed. If **Report a vulnerability** is visible under **Security → Advisories**, use that private form. If the button is absent, post only a request for private contact, with no vulnerability details, proof of concept, credentials or logs. Wait for a private reply before sharing the report. [Private reporting page](https://github.com/Ganzzis/luci-app-family-control/security/advisories/new)

In a private report, give the package version or commit, firmware and target, security impact and a minimal reproduction with synthetic data. Report bypasses, unexpected loss of access, and unauthorized control privately when they could affect other users. Replace device identifiers and addresses, and omit passwords, access tokens, bot tokens and full router backups. The maintainer will coordinate validation and disclosure with the reporter.

If a router loses access after a change, use the [local recovery procedure](docs/INSTALLATION.md#emergency-recovery) before collecting diagnostics. Keep LuCI and SSH restricted to your trusted management network.

Maintainers can find the enablement and delivery test in the [publication checklist](docs/PUBLICATION_CHECKLIST.md#private-reporting).

## Security scope

Existing LuCI authentication and narrow write ACLs protect privileged operations. The app manages its own nftables table. A MAC-based router policy depends on which traffic reaches the router with a visible source MAC. MAC changes, alternate gateways and out-of-band paths are outside that enforcement boundary. [Architecture and limitations](ARCHITECTURE.md)
