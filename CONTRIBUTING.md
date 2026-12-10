# Contributing

Start with [the handoff](HANDOFF.md) and [development status](DEVELOPMENT_STATUS.md), then read [the agent instructions](AGENTS.md). Work in a feature branch and open a draft pull request. Keep changes small enough to test independently. For v0.2.1, update both status files and push after each verified milestone. Preserve the previous build tag and keep the pull request in draft until hardware testing and owner approval.

## Verification

Run the static checks from the repository root.

```sh
tests/check.sh
```

Run the packet-path and proxy tests inside isolated namespaces using the setup in [GitHub Actions](.github/workflows/ci.yml). Test package installs, upgrades and removal in disposable OpenWrt fixtures. Use [the hardware checklist](docs/TEST_PLAN.md) when a test router is available. Report simulations and physical tests separately and identify the tested commit, firmware and target. For nftables changes, document hook and priority, IPv4 and IPv6 behavior, flow offloading and rollback. For privileged input changes, include invalid inputs in the test coverage.

Tests, issue reports, sample configurations, screenshots and CI logs must use synthetic identifiers. Use locally administered fixture MACs and documentation IP ranges. Redact network details before sharing router output. Report security issues through [the security policy](SECURITY.md).

## Licensing

Family Control code and bundled project artwork are available under [MIT](LICENSE). Record the source, license and required notices for any asset you copy or adapt. Ordinary LuCI, firewall4, libubox and OpenWrt tools remain separate system dependencies under their own licenses. The SDK and browser test dependencies run in the build environment. The APKs distribute the app files and the optional Russian translation, with dependency declarations for the router packages. [APK definition](Makefile)

## Publication checklist

- Check tracked files and Git history reachable from remote branches and tags for personal data and credentials. Review commit author and committer fields separately from file contents.
- Check every demo screenshot and image for visible personal data and embedded metadata. Verify that fixture data are synthetic. Record what you reviewed and repeat the check on the release commit.
- Review contributor metadata and obtain approval for any required redaction before making the repository public. Coordinate any history rewrite separately.
- Confirm that the license and any third-party notices cover all shipped files, including icons and fixtures.
- Confirm a private vulnerability reporting channel and complete the hardware, upgrade, removal and rollback tests before advertising the platform or distributing a verified installer. [Test checklist](docs/TEST_PLAN.md)

[Open publication gates and initial audit](docs/PUBLICATION_CHECKLIST.md)
