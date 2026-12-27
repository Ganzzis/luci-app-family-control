# OpenWrt Family Control

[Русский](README.ru.md)
[Optional Telegram control in v0.3.0 and rollback](docs/TELEGRAM_BOT.md#english-quick-start)


Family Control is a local LuCI app for managing when household devices can reach the internet. It discovers devices from network observations and DHCP leases, and applies timed or indefinite blocks by MAC address. The dashboard groups managed and discovered devices and supports English and Russian.

No account, telemetry or external dashboard assets are required. The router's existing LuCI login protects the app.

## Installer and test build

The signed v0.2.1 release includes an installer. Verify its digest and release key through a trusted channel independent of the release page before running it. Keep the full [MIT notice](LICENSE) with copies you redistribute. [Bootstrap verification](docs/RELEASE_SIGNING.md#verify-the-v021-bootstrap-independently)

**v0.2.1-r1 is intended for controlled testing.** The current SDK target is OpenWrt 25.12.x with APK, LuCI and firewall4. The initial hardware target is Xiaomi Redmi Router AX6S (`mediatek/mt7622`, `aarch64_cortex-a53`). The built artifacts and exact verification results are listed in the [development status](DEVELOPMENT_STATUS.md). Consult the [platform and network limits](docs/INSTALLATION.md#platform-and-network-limits) before testing.

- [Install, remove or roll back on a test router](docs/INSTALLATION.md)
- [Restore access in an emergency](docs/INSTALLATION.md#emergency-recovery)
- [Hardware test checklist](docs/TEST_PLAN.md)
- [Firewall and package architecture](ARCHITECTURE.md)
- [Changelog](CHANGELOG.md) · [Roadmap](ROADMAP.md) · [Contributing](CONTRIBUTING.md) · [Security](SECURITY.md)

[MIT license](LICENSE).
