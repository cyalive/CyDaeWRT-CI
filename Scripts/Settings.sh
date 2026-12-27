#!/bin/bash
. $(dirname "$(realpath "$0")")/function.sh
#移除luci-app-attendedsysupgrade
sed -i "/attendedsysupgrade/d" $(find ./feeds/luci/collections/ -type f -name "Makefile")
#修改默认主题
sed -i "s/luci-theme-bootstrap/luci-theme-$WRT_THEME/g" $(find ./feeds/luci/collections/ -type f -name "Makefile")
#修改immortalwrt.lan关联IP
sed -i "s/192\.168\.[0-9]*\.[0-9]*/$WRT_IP/g" $(find ./feeds/luci/modules/luci-mod-system/ -type f -name "flash.js")
#添加编译日期标识
sed -i "s/(\(luciversion || ''\))/(\1) + (' \/ HonkWRT-$WRT_DATE')/g" $(find ./feeds/luci/modules/luci-mod-status/ -type f -name "10_system.js")

WIFI_SH=$(find ./target/linux/{mediatek/filogic,qualcommax}/base-files/etc/uci-defaults/ -type f -name "*set-wireless.sh" 2>/dev/null)
WIFI_UC="./package/network/config/wifi-scripts/files/lib/wifi/mac80211.uc"
ROUTER_TOOL="./package/emortal/luci-app-router-tool/root/etc/config/router-tool"
if [ -f "$WIFI_SH" ]; then
	#修改WIFI名称
	sed -i "s/BASE_SSID='.*'/BASE_SSID='$WRT_SSID'/g" $WIFI_SH
	#修改WIFI密码
	sed -i "s/BASE_WORD='.*'/BASE_WORD='$WRT_WORD'/g" $WIFI_SH
elif [ -f "$WIFI_UC" ]; then
	#修改WIFI名称
	sed -i "s/ssid='.*'/ssid='$WRT_SSID'/g; s/ssid '.*'/ssid '$WRT_SSID'/g" $WIFI_UC
	#修改WIFI密码
	sed -i "s/key='.*'/key='$WRT_WORD'/g; s/key '.*'/key '$WRT_WORD'/g" $WIFI_UC
	#修改WIFI地区
	sed -i "s/country='.*'/country='CN'/g" $WIFI_UC
	#修改WIFI加密
	sed -i "s/encryption='.*'/encryption='psk2+ccmp'/g" $WIFI_UC
fi
if [ -f "$ROUTER_TOOL" ]; then
	sed -i "s/ssid '.*'/ssid '$WRT_SSID'/g; s/key '.*'/key '$WRT_WORD'/g" "$ROUTER_TOOL"
fi

CFG_FILE="./package/base-files/files/bin/config_generate"
#修改默认IP地址
sed -i "s/192\.168\.[0-9]*\.[0-9]*/$WRT_IP/g" $CFG_FILE
#修改默认主机名
sed -i "s/hostname='.*'/hostname='$WRT_NAME'/g" $CFG_FILE

if [ -d "./feeds/packages/net/vlmcsd" ] && [ -f "../patches/001-fix_compile_with_ccache.patch" ]; then
	vlmcsd_patches="./feeds/packages/net/vlmcsd/patches/"
	mkdir -p $vlmcsd_patches && cp -f ../patches/001-fix_compile_with_ccache.patch $vlmcsd_patches
fi

if [ -f "./package/emortal/default-settings/files/99-default-settings-chinese" ]; then
	sed -i 's/mirrors.vsean.net\/openwrt/mirror.nju.edu.cn\/immortalwrt/g' ./package/emortal/default-settings/files/99-default-settings-chinese
fi

#配置文件修改
echo "CONFIG_PACKAGE_luci=y" >> ./.config
echo "CONFIG_LUCI_LANG_zh_Hans=y" >> ./.config
echo "CONFIG_PACKAGE_luci-theme-$WRT_THEME=y" >> ./.config
#echo "CONFIG_PACKAGE_luci-app-$WRT_THEME-config=y" >> ./.config

#手动调整的插件
if [ -n "$WRT_PACKAGE" ]; then
	echo -e "$WRT_PACKAGE" >> ./.config
fi

#高通平台调整
DTS_PATH="./target/linux/qualcommax/dts/"
if [[ "${WRT_TARGET^^}" == *"QUALCOMMAX"* ]]; then
	# 仅在旧版带 nss_packages feed 的分支上配置 NSS；owrt 分支使用原生开源 PPE
	if [ -d "./feeds/nss_packages" ] || [ -d "./feeds/sqm_scripts_nss" ]; then
		#取消nss相关feed
		echo "CONFIG_FEED_nss_packages=n" >> ./.config
		echo "CONFIG_FEED_sqm_scripts_nss=n" >> ./.config
		#开启sqm-nss插件
		echo "CONFIG_PACKAGE_luci-app-sqm=y" >> ./.config
		echo "CONFIG_PACKAGE_sqm-scripts-nss=y" >> ./.config
		#设置NSS版本
		echo "CONFIG_NSS_FIRMWARE_VERSION_11_4=n" >> ./.config
		if [[ "${WRT_CONFIG,,}" == *"ipq50"* ]]; then
			echo "CONFIG_NSS_FIRMWARE_VERSION_12_2=y" >> ./.config
		else
			echo "CONFIG_NSS_FIRMWARE_VERSION_12_5=y" >> ./.config
		fi
	fi
	#无WIFI配置调整Q6大小
	if [[ "${WRT_CONFIG,,}" == *"wifi"* && "${WRT_CONFIG,,}" == *"no"* ]]; then
		find $DTS_PATH -type f ! -iname '*nowifi*' -exec sed -i 's/ipq\(6018\|8074\).dtsi/ipq\1-nowifi.dtsi/g' {} +
		echo "qualcommax set up nowifi successfully!"
	fi
	#其他调整
	echo "CONFIG_PACKAGE_kmod-usb-serial-qualcomm=y" >> ./.config
fi

# =========================================================
# 注入 kenzok8/dllkids 独立 honk 软件源 (仅限 apk 环境)
# =========================================================
echo "Setting up custom apk repository for dllkids honk sub-feed..."
# 确保 .config 已通过 defconfig 解析出 CONFIG_TARGET_ARCH_PACKAGES 与 CONFIG_USE_APK
if ! grep -q '^CONFIG_TARGET_ARCH_PACKAGES=' ./.config; then
	make defconfig >/dev/null
fi

if grep -q '^CONFIG_USE_APK=y' ./.config; then
	# 从编译好的 .config 中提取架构名称 (例如: aarch64_cortex-a53)
	TARGET_ARCH=$(grep -oP '^CONFIG_TARGET_ARCH_PACKAGES="\K[^"]+' ./.config)

	if [ -n "$TARGET_ARCH" ]; then
		mkdir -p ./files/etc/apk/keys
		mkdir -p ./files/etc/apk/repositories.d

		# 下载 dllkids 的 ECDSA 公钥
		if wget -qO ./files/etc/apk/keys/dllkids-feed.pub.pem "https://down.dllkids.xyz/openwrt-feed/keys/dllkids-feed.pub.pem" && [ -s ./files/etc/apk/keys/dllkids-feed.pub.pem ]; then
			chmod 644 ./files/etc/apk/keys/dllkids-feed.pub.pem

			# 写入独立 honk 软件源列表 (使用 apk-tools v3 规范的 packages.adb，仅含 honk 套件，不干扰官方源包版本)
			echo "https://down.dllkids.xyz/openwrt-feed/honk/25.12/${TARGET_ARCH}/packages.adb" > ./files/etc/apk/repositories.d/customfeeds.list

			echo "dllkids honk sub-feed for ${TARGET_ARCH} successfully injected into firmware."
		else
			rm -f ./files/etc/apk/keys/dllkids-feed.pub.pem
			echo "Warning: Failed to download dllkids-feed.pub.pem, skipping dllkids honk sub-feed injection."
		fi
	else
		echo "Warning: Could not detect TARGET_ARCH, skipping dllkids honk sub-feed injection."
	fi
else
	echo "Non-apk environment detected, skipping dllkids honk apk sub-feed injection."
fi

#亚瑟修复USB2.0日志报错问题
#wget -qO - https://github.com/davidtall/immortalwrt/commit/ce39feb4.patch | patch -p1
#cat ./target/linux/qualcommax/dts/ipq6000-re-ss-01.dts