#!/bin/bash
set -euo pipefail

EXPECTED_KERNEL=${EXPECTED_KERNEL:-7.0.14-8-pve}
EXPECTED_SRCVERSION=0DD78819EEED31096AACE04
NIC=0000:02:00.0
REPO_DIR=$(cd "$(dirname "$0")/.." && pwd)
MODULE="$REPO_DIR/build/r8169.ko"
KERNEL_MODULE_DIR="/lib/modules/$EXPECTED_KERNEL/kernel/drivers/net/ethernet/realtek"
UPDATE_MODULE_DIR="/lib/modules/$EXPECTED_KERNEL/updates/pvbox"
BACKUP_DIR="/usr/local/lib/pvbox-r8169/$EXPECTED_KERNEL"

test "${EUID:-$(id -u)}" -eq 0 || {
	echo "Run as root." >&2
	exit 1
}
test "$(uname -r)" = "$EXPECTED_KERNEL" || {
	echo "Refusing installation on untested kernel $(uname -r)." >&2
	exit 1
}
test "$(cat "/sys/bus/pci/devices/$NIC/vendor")" = 0x10ec
test "$(cat "/sys/bus/pci/devices/$NIC/device")" = 0x8168
test "$(cat "/sys/bus/pci/devices/$NIC/subsystem_vendor")" = 0x1734
test "$(cat "/sys/bus/pci/devices/$NIC/subsystem_device")" = 0x11ff
test -s "$MODULE" || {
	echo "Missing $MODULE; run scripts/fetch-build.sh first." >&2
	exit 1
}
test "$(modinfo -F srcversion "$MODULE")" = "$EXPECTED_SRCVERSION" || {
	echo "Unexpected module srcversion; refusing installation." >&2
	exit 1
}

mkdir -p "$BACKUP_DIR" "$UPDATE_MODULE_DIR"
if test ! -s "$BACKUP_DIR/r8169-stock.ko"; then
	install -m 0644 "$KERNEL_MODULE_DIR/r8169.ko" "$BACKUP_DIR/r8169-stock.ko"
fi
install -m 0644 "$MODULE" "$BACKUP_DIR/r8169.ko"
install -m 0644 "$MODULE" "$UPDATE_MODULE_DIR/r8169.ko"

# initramfs-tools selects the in-tree path on this Proxmox installation, so the
# original is backed up above before placing the custom module there as well.
install -m 0644 "$MODULE" "$KERNEL_MODULE_DIR/r8169.ko"
install -m 0755 "$REPO_DIR/scripts/pvbox-r8169-aspm" /usr/local/sbin/pvbox-r8169-aspm
install -m 0644 "$REPO_DIR/systemd/pvbox-r8169-aspm.service" /etc/systemd/system/pvbox-r8169-aspm.service

depmod -a "$EXPECTED_KERNEL"
update-initramfs -u -k "$EXPECTED_KERNEL"
systemctl daemon-reload
systemctl enable pvbox-r8169-aspm.service

echo "Installed for $EXPECTED_KERNEL. Reboot locally when ready, then run scripts/diagnose.sh."
