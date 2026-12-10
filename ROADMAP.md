# Roadmap

| Version | Planned scope |
| --- | --- |
| v0.2.1 | Earlier filtering for transparent proxy traffic, the redesigned LuCI dashboard, device removal, duration picker fixes and regression coverage. |
| v0.3.0 | Weekday schedules, recurring blocks and device groups. |
| v0.4.0 | Optional on-router Telegram bot and secure remote control. [Architecture and acceptance criteria](docs/TELEGRAM_BOT.md) |
| v0.5.0 | One-command installer with upgrade, uninstall and version rollback. Begin with verified targets and document each additional platform individually. |
| v1.0.0 | Stable public release. |

A public beta may precede v1.0.0 after maintainers verify blocking and safe package installation on the declared hardware, exercise removal and rollback, review the security reporting channel, and approve publication. [Test checklist](docs/TEST_PLAN.md) · [Security policy](SECURITY.md) · [Publication checklist](CONTRIBUTING.md#publication-checklist)

The signed APK installer moves into v0.2.1. The LuCI updater in v0.3.0 should reuse its trust, compatibility and rollback path. [Release signing](docs/RELEASE_SIGNING.md).

## Release trust improvements

For the next installer and updater releases, publish bootstrap checksums signed with the release key so an independently trusted public key can authenticate the installer. Document how users get that key, and define key rotation and revocation without silently replacing a user's pinned key. Use immutable releases when available and record the mapping from each signed bundle to its source commit.
