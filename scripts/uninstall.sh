#!/bin/bash
set -euo pipefail

EXPECTED_KERNEL=${EXPECTED_KERNEL:-7.0.14-8-pve}
REPO_DIR=$(cd "$(dirname "$0")/.." && pwd)
BACKUP="/usr/local/lib/pvbox-r8169/$EXPECTED_KERNEL/r8169-stock.ko"
KERNEL_MODULE="/lib/modules/$EXPECTED_KERNEL/kernel/drivers/net/ethernet/realtek/r8169.ko"

test "${EUID:-$(id -u)}" -eq 0 || {
	echo "Run as root." >&2
	exit 1
}
test -s "$BACKUP" || {
	echo "Stock-module backup not found: $BACKUP" >&2
	exit 1
}

systemctl disable --now pvbox-r8169-aspm.service 2>/dev/null || true
/usr/local/sbin/pvbox-r8169-aspm disable 2>/dev/null || true
install -m 0644 "$BACKUP" "$KERNEL_MODULE"
rm -f "/lib/modules/$EXPECTED_KERNEL/updates/pvbox/r8169.ko"
rm -f /etc/systemd/system/pvbox-r8169-aspm.service
rm -f /usr/local/sbin/pvbox-r8169-aspm
depmod -a "$EXPECTED_KERNEL"
update-initramfs -u -k "$EXPECTED_KERNEL"
systemctl daemon-reload

echo "Restored the stock module. Reboot to finish the rollback."
