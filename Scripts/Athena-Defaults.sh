#!/bin/sh
# Settings.sh prepends the factory Wi-Fi password at build time.

# Keep this script for runtime; a build host cannot detect the device's radios.
[ -z "${IPKG_INSTROOT:-}" ] || exit 1

. /lib/functions.sh
. /lib/functions/system.sh

[ "$(board_name)" = "jdcloud,re-cs-02" ] || exit 0

# boot records whether wireless config existed before wifi config ran.
# A restored config must be left alone, including its SSIDs and radio settings.
[ -f /tmp/.uci/athena-wireless-fresh ] || exit 0

find_radios() {
	local radio="$1" band path phy
	config_get band "$radio" band
	config_get path "$radio" path
	config_get phy "$radio" phy
	[ -n "$path" ] || path=$(readlink -f "/sys/class/ieee80211/$phy/device")
	case "$band" in
		2g) RADIO_2G="$radio" ;;
		5g)
			# RE-CS-02's QCN9074 (4x4) is PCIe; the other 5G radio is on AHB.
			case "$path" in *pci*) RADIO_5G="$radio" ;; esac
			;;
	esac
}

configure_radio() {
	local radio="$1"
	uci set "wireless.$radio.country=US"
	case "$radio" in
		"$RADIO_2G") uci set "wireless.$radio.disabled=0" ;;
		"$RADIO_5G")
			uci set "wireless.$radio.disabled=0"
			uci set "wireless.$radio.channel=44"
			uci set "wireless.$radio.htmode=HE160"
			;;
		*) uci set "wireless.$radio.disabled=1" ;;
	esac
}

configure_iface() {
	local iface="$1" device mode ssid
	config_get device "$iface" device
	config_get mode "$iface" mode
	[ "$mode" = "ap" ] || return 0
	case "$device" in
		"$RADIO_2G") ssid='JDC_AX6600_2.4G' ;;
		"$RADIO_5G") ssid='林夕的JDC_AX6600_5G' ;;
		*) uci set "wireless.$iface.disabled=1"; return 0 ;;
	esac
	uci set "wireless.$iface.ssid=$ssid"
	uci set "wireless.$iface.encryption=psk2+ccmp"
	uci set "wireless.$iface.key=$WIFI_PASSWORD"
	uci set "wireless.$iface.disabled=0"
}

config_load wireless
config_foreach find_radios wifi-device
if [ -z "$RADIO_2G" ] || [ -z "$RADIO_5G" ]; then
	logger -t athena-defaults 'Cannot identify the 2.4G and PCIe 5G radios; skipping factory Wi-Fi settings'
	exit 1
fi

config_foreach configure_radio wifi-device
config_foreach configure_iface wifi-iface
uci commit wireless || exit 1

exit 0
