# OpenWrt Family Control

Local parental controls for LuCI on OpenWrt 25.12.x. Enroll a home-network device by MAC address, give it a name, and manage its routed IPv4 and IPv6 internet access with timed or indefinite blocks. English and Russian are available through LuCI's language settings.

**v0.2.0 is a test build.** The initial hardware target is Xiaomi Redmi Router AX6S, `mediatek/mt7622`, `aarch64_cortex-a53`. Use the hardware validation plan on a spare router or an isolated test network.

- [Development status](DEVELOPMENT_STATUS.md)
- [Hardware validation](docs/TEST_PLAN.md)
- [Product requirements](SPECIFICATION.md)
- [Firewall scope, package lifecycle and recovery](ARCHITECTURE.md)
