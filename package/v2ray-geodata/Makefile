#
# Copyright (C) 2015-2016 OpenWrt.org
#
# This is free software, licensed under the GNU General Public License v3.
#

include $(TOPDIR)/rules.mk

PKG_NAME:=v2ray-geodata
PKG_VERSION:=$(shell date "+%Y.%m.%d")
PKG_RELEASE:=1

PKG_BUILD_DIR:=$(BUILD_DIR)/$(PKG_NAME)

PKG_LICENSE_FILES:=LICENSE
PKG_MAINTAINER:=sbwml <admin@cooluc.com>

include $(INCLUDE_DIR)/package.mk

define Package/v2ray-geodata/default
  SECTION:=net
  CATEGORY:=Network
  SUBMENU:=IP Addresses and Names
  URL:=https://www.v2fly.org
  PKGARCH:=all
endef

define Package/v2ray-geoip
  $(call Package/v2ray-geodata/default)
  TITLE:=GeoIP List for V2Ray
  LICENSE:=CC-BY-SA-4.0
endef

define Package/v2ray-geosite
  $(call Package/v2ray-geodata/default)
  TITLE:=Geosite List for V2Ray
  LICENSE:=GPL-3.0
endef

define Package/v2ray-geodata-updater
  $(call Package/v2ray-geodata/default)
  TITLE:=Geodata Updater for V2Ray
  LICENSE:=GPL-3.0
endef

GEOIP_URL:=https://github.com/Loyalsoldier/geoip/releases/latest/download/geoip.dat
GEOSITE_URL:=https://github.com/Loyalsoldier/v2ray-rules-dat/releases/latest/download/geosite.dat

define Build/Compile
	( \
		cd $(PKG_BUILD_DIR) && \
		curl -fsSL $(GEOIP_URL) -o geoip.dat && \
		curl -fsSL $(GEOSITE_URL) -o geosite.dat && \
		GEOIP_SHA=$$(curl -fsSL $(GEOIP_URL).sha256sum | awk '{print $$1}') && \
		GEOSITE_SHA=$$(curl -fsSL $(GEOSITE_URL).sha256sum | awk '{print $$1}') && \
		[ -n "$$GEOIP_SHA" ] && [ "$$GEOIP_SHA" = "$$(sha256sum geoip.dat | awk '{print $$1}')" ] && \
		[ -n "$$GEOSITE_SHA" ] && [ "$$GEOSITE_SHA" = "$$(sha256sum geosite.dat | awk '{print $$1}')" ] \
	)
endef

define Package/v2ray-geoip/install
	$(INSTALL_DIR) $(1)/usr/share/v2ray
	$(INSTALL_DATA) $(PKG_BUILD_DIR)/geoip.dat $(1)/usr/share/v2ray/geoip.dat
endef

define Package/v2ray-geosite/install
	$(INSTALL_DIR) $(1)/usr/share/v2ray
	$(INSTALL_DATA) $(PKG_BUILD_DIR)/geosite.dat $(1)/usr/share/v2ray/geosite.dat
endef

define Package/v2ray-geodata-updater/install
	$(INSTALL_DIR) $(1)/bin
	$(INSTALL_BIN) ./v2ray-geodata-updater $(1)/bin/
	$(INSTALL_DIR) $(1)/etc/uci-defaults
	$(INSTALL_BIN) ./init.sh $(1)/etc/uci-defaults/xxx-v2ray-geodata-updater
endef

$(eval $(call BuildPackage,v2ray-geoip))
$(eval $(call BuildPackage,v2ray-geosite))
$(eval $(call BuildPackage,v2ray-geodata-updater))
