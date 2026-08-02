#!/bin/bash
set -euo pipefail

NIC=${NIC:-0000:02:00.0}
ROOT_PORT=${ROOT_PORT:-0000:00:1d.0}
NIC_SHORT=${NIC#0000:}
ROOT_SHORT=${ROOT_PORT#0000:}
NIC_IF=$(basename "$(find "/sys/bus/pci/devices/$NIC/net" -mindepth 1 -maxdepth 1 -print -quit)")

echo "Kernel: $(uname -r)"
lspci -nns "$NIC_SHORT"
echo "Driver: $(ethtool -i "$NIC_IF" | awk -F': ' '/^(driver|version|firmware-version):/ {printf "%s=%s ", $1, $2}')"
echo "Interface: $NIC_IF"
ethtool "$NIC_IF" | grep -E 'Speed:|Duplex:|Auto-negotiation:|Link detected:'
echo "LnkCtl root/NIC: $(setpci -s "$ROOT_SHORT" CAP_EXP+10.w) / $(setpci -s "$NIC_SHORT" CAP_EXP+10.w)"
for device in "$ROOT_PORT" "$NIC"; do
	echo "AER $device"
	cat "/sys/bus/pci/devices/$device/aer_dev_correctable"
done
if test -r /sys/module/r8169/srcversion; then
	echo "Loaded r8169 srcversion: $(cat /sys/module/r8169/srcversion)"
fi
