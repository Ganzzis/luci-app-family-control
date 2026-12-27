include $(TOPDIR)/rules.mk

PKG_VERSION:=0.3.0
PKG_RELEASE:=1
PKG_PO_VERSION:=$(PKG_VERSION)-r$(PKG_RELEASE)
PKG_LICENSE:=MIT
PKG_LICENSE_FILES:=LICENSE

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

# Report the exact APK version without spawning the package manager per request.
define Build/Prepare/luci-app-family-control
	printf '%s\n' '$(PKG_VERSION)-r$(PKG_RELEASE)' > $(PKG_BUILD_DIR)/root/usr/share/family-control/version
	$(INSTALL_DIR) $(PKG_BUILD_DIR)/root/usr/share/licenses/luci-app-family-control
	$(INSTALL_DATA) ./LICENSE $(PKG_BUILD_DIR)/root/usr/share/licenses/luci-app-family-control/LICENSE
endef

# Register the translation ourselves so its APK can carry its own license.
override LUCI_LANGUAGES :=
include $(TOPDIR)/feeds/luci/luci.mk
override undefine LUCI_LANGUAGES

$(eval $(call LuciTranslation,ru,ru))
define Package/luci-i18n-family-control-ru/install +=
	$(INSTALL_DIR) $(1)/usr/share/licenses/luci-i18n-family-control-ru
	$(INSTALL_DATA) ./LICENSE $(1)/usr/share/licenses/luci-i18n-family-control-ru/LICENSE
endef
$(eval $(call BuildPackage,luci-i18n-family-control-ru))

# call BuildPackage - OpenWrt buildroot signature

define Package/family-control-telegram
  SECTION:=net
  CATEGORY:=Network
  TITLE:=Optional Telegram control for Family Control
  DEPENDS:=+luci-app-family-control +curl +ca-bundle +ucode +ucode-mod-fs +ucode-mod-ubus
  PKGARCH:=all
  USERID:=fctg:fctg
endef

define Package/family-control-telegram/install
	$(CP) ./telegram/* $(1)/
	$(INSTALL_DIR) $(1)/usr/share/licenses/family-control-telegram
	$(INSTALL_DATA) ./LICENSE $(1)/usr/share/licenses/family-control-telegram/LICENSE
endef

define Package/family-control-telegram/postinst
#!/bin/sh
[ -n "$$IPKG_INSTROOT" ] && exit 0
mkdir -p /etc/family-telegram
chmod 0711 /etc/family-telegram
killall -HUP ubusd 2>/dev/null || true
/etc/init.d/rpcd reload || true
endef

define Package/family-control-telegram/postrm
#!/bin/sh
[ -n "$$IPKG_INSTROOT" ] && exit 0
if [ "$$PKG_UPGRADE" != 1 ]; then
	rm -f /etc/family-telegram/key /etc/family-telegram/config /var/run/fctg/state
fi
killall -HUP ubusd 2>/dev/null || true
/etc/init.d/rpcd reload || true
endef
$(eval $(call BuildPackage,family-control-telegram))
