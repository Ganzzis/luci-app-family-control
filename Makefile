include $(TOPDIR)/rules.mk

PKG_VERSION:=0.1.0
PKG_RELEASE:=1
PKG_PO_VERSION:=$(PKG_VERSION)-r$(PKG_RELEASE)
PKG_LICENSE:=MIT

LUCI_TITLE:=Family Control
LUCI_DEPENDS:=+luci-base +firewall4 +flock +ip-tiny +jshn
LUCI_PKGARCH:=all

# OpenWrt's default lifecycle handles init links and LuCI's uci-defaults.
define Package/luci-app-family-control/conffiles
/etc/config/family_control
endef

define Package/luci-app-family-control/prerm
#!/bin/sh
[ -n "$${IPKG_INSTROOT}" ] && exit 0
/usr/sbin/family-control retire >/dev/null || exit 1
endef

define Package/luci-app-family-control/postrm
#!/bin/sh
[ -n "$${IPKG_INSTROOT}" ] && exit 0
rm -f /tmp/luci-indexcache /tmp/luci-indexcache.*
/etc/init.d/rpcd reload
endef

include $(TOPDIR)/feeds/luci/luci.mk

# call BuildPackage - OpenWrt buildroot signature
