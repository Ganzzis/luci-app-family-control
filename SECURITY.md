# Security policy

Family Control currently distributes test artifacts. See the [development status](DEVELOPMENT_STATUS.md) for verified versions and the [support table](docs/INSTALLATION.md#platform-and-network-limits) for hardware scope.

## Report a security issue

Use **Security → Report a vulnerability** on GitHub if the repository offers private reporting. If it is unavailable, contact the maintainer privately or open a public issue asking for a private contact without describing the vulnerability. A maintainer must verify the private reporting channel before opening the repository to the public. [Repository security page](https://github.com/Ganzzis/luci-app-family-control/security)

In a private report, give the package version or commit, firmware and target, security impact and a minimal reproduction with synthetic data. Report bypasses, unexpected loss of access, and unauthorized control privately when they could affect other users. Replace device identifiers and addresses, and omit passwords, access tokens, bot tokens and full router backups. The maintainer will coordinate validation and disclosure with the reporter.

If a router loses access after a change, use the [local recovery procedure](docs/INSTALLATION.md#emergency-recovery) before collecting diagnostics. Keep LuCI and SSH restricted to your trusted management network.

## Security scope

Existing LuCI authentication and narrow write ACLs protect privileged operations. The app manages its own nftables table. A MAC-based router policy depends on which traffic reaches the router with a visible source MAC. MAC changes, alternate gateways and out-of-band paths are outside that enforcement boundary. [Architecture and limitations](ARCHITECTURE.md)
