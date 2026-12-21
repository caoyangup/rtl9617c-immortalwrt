#!/bin/bash
#
# 基于 P3TERX/Actions-OpenWrt 模板改造
# File name: diy-part2.sh
# Description: RTL9617C OpenWrt DIY script part 2（在 .config 加载之后运行，cwd = openwrt 根目录）
#
#   1) 时区 Asia/Shanghai (CST-8)
#   2) 校验 files/www/iptv.m3u8 是否被带入（只校验，不生成）
#
# 本仓库原则：**除下面这两项，其余全部保持 ponwrt 上游默认**。
#   - 不改默认 LAN 地址（上游 192.168.1.1）
#   - 不改主机名（上游 OpenWrt）
#   - 不改主题（ponwrt 用 ImmortalWrt 的 luci feeds，默认已是 argon）
#   - 不加固件版本后缀（保持上游 DISTRIB_DESCRIPTION 原样）
#
# 想改其中任何一项时，在对应位置显式加回改写逻辑即可。

set -euo pipefail

echo "=========================================="
echo "默认值定制：时区 (diy-part2.sh)"
echo "=========================================="

# ---------------------------------------------------------
# 1. 修改 config_generate 的默认值（首次开机生成的 /etc/config/system）
#   只动时区，LAN / 主机名等保持上游。
# ---------------------------------------------------------
CFG="package/base-files/files/bin/config_generate"

if [ -f "$CFG" ]; then
  sed -i "s/option timezone.*/option timezone 'CST-8'/" "$CFG"
  sed -i "s/option zonename.*/option zonename 'Asia\/Shanghai'/" "$CFG"
  echo "✅ config_generate 默认时区 -> CST-8 / Asia/Shanghai"
else
  echo "::warning::未找到 $CFG，跳过默认值修改"
fi

# ---------------------------------------------------------
# 2. 自定义配置（CONFIG_NAME=custom）专属默认值
#    - LAN 默认 10.10.10.1/24
#    - 预置当前 WiFi 配置（2.4G / 5G）
#    - 预置 daeuniverse 软件源与公钥（首次开机后手动 apk add honk）
# ---------------------------------------------------------
if [ "${CONFIG_NAME:-auto}" = "custom" ]; then
  if [ -f "$CFG" ] && grep -q 'lan) ipad=${ipaddr:-"192.168.1.1"}' "$CFG"; then
    sed -i 's|lan) ipad=${ipaddr:-"192.168.1.1"}|lan) ipad=${ipaddr:-"10.10.10.1"}|' "$CFG"
    echo "✅ config_generate 默认 LAN -> 10.10.10.1/24"
  else
    echo "::warning::未找到 $CFG 的 LAN 默认地址，跳过 LAN 修改"
  fi

  mkdir -p files/etc/config
  cat > files/etc/config/wireless <<'EOF'
config wifi-device 'radio0'
	option type 'mac80211'
	option path 'soc/f4326000.pcie/pci0001:00/0001:00:00.0/0001:01:00.0'
	option band '2g'
	option channel 'auto'
	option htmode 'HE40'
	option country 'CN'
	option cell_density '0'

config wifi-iface 'default_radio0'
	option device 'radio0'
	option network 'lan'
	option mode 'ap'
	option ssid 'ChinaNet-4Q6W'
	option encryption 'psk-mixed'
	option disabled '0'
	option key 't36ig9a2'

config wifi-device 'radio1'
	option type 'mac80211'
	option path 'soc/f4325000.pcie/pci0000:00/0000:00:00.0/0000:01:00.0'
	option band '5g'
	option channel 'auto'
	option htmode 'HE160'
	option country 'CN'
	option cell_density '0'

config wifi-iface 'default_radio1'
	option device 'radio1'
	option network 'lan'
	option mode 'ap'
	option ssid 'ChinaNet-4Q6W_5G'
	option encryption 'psk-mixed'
	option disabled '0'
	option key 't36ig9a2'
EOF
  echo "✅ 已写入默认 WiFi 配置（ChinaNet-4Q6W / ChinaNet-4Q6W_5G）"

  mkdir -p files/etc/apk/keys files/etc/apk/repositories.d
  cp -f configs/daeuniverse.pem files/etc/apk/keys/daeuniverse.pem
  cat > files/etc/apk/repositories.d/daeuniverse.list <<'EOF'
@daeuniverse https://openwrt.daeuniverse.org/25.12/packages/aarch64_cortex-a53/packages.adb
EOF
  echo "✅ 已预置 daeuniverse 软件源与公钥（开机后手动 apk update && apk add honk）"
fi

# ---------------------------------------------------------
# 3. 校验 IPTV 列表已随 files/ 带入
#    workflow 在上一步已执行 `mv files openwrt/files`，OpenWrt 构建系统会把
#    files/ 的内容原样覆盖进 rootfs。这里只做存在性与内容校验，出问题早报错。
#    → 最终固件里的路径：/www/iptv.m3u8
#    → 访问地址：http://192.168.1.1/iptv.m3u8
# ---------------------------------------------------------
IPTV="files/www/iptv.m3u8"

if [ -f "$IPTV" ]; then
  if head -n 1 "$IPTV" | grep -q '^#EXTM3U'; then
    echo "✅ IPTV 列表已带入: /www/iptv.m3u8 ($(grep -c '^#EXTINF' "$IPTV") 个频道, $(wc -c < "$IPTV") 字节)"
  else
    echo "::error::$IPTV 首行不是 #EXTM3U，文件可能损坏"
    exit 1
  fi
else
  echo "::warning::files/www/iptv.m3u8 不存在，固件将不含 IPTV 列表"
fi

echo "=========================================="
echo "diy-part2.sh 完成"
echo "=========================================="
