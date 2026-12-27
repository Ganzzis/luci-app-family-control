# Roadmap

| Version | Planned scope |
| --- | --- |
| v0.2.1 | Earlier filtering for transparent proxy traffic, the redesigned LuCI dashboard, device removal, duration picker fixes and regression coverage. |
| v0.3.0 | Optional on-router Telegram bot, LuCI pairing and remote control. [Test guide](docs/TELEGRAM_BOT.md) |
| Later | Schedules, recurring blocks, device groups and the LuCI updater. |
| v1.0.0 | Stable public release. |

A public beta may precede v1.0.0 after maintainers verify blocking and safe package installation on the declared hardware, exercise removal and rollback, review the security reporting channel, and approve publication. [Test checklist](docs/TEST_PLAN.md) · [Security policy](SECURITY.md) · [Publication checklist](CONTRIBUTING.md#publication-checklist)

The signed APK installer shipped in v0.2.1. A future LuCI updater should reuse its trust, compatibility and rollback path. [Release signing](docs/RELEASE_SIGNING.md).
