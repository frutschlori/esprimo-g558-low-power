#!/bin/bash
set -euo pipefail

EXPECTED_KERNEL=${EXPECTED_KERNEL:-7.0.14-8-pve}
UBUNTU_TAG=Ubuntu-7.0.0-28.28i3
BASE_URL="https://git.launchpad.net/~ubuntu-kernel/ubuntu/+source/linux/+git/resolute/plain/drivers/net/ethernet/realtek"
REPO_DIR=$(cd "$(dirname "$0")/.." && pwd)
BUILD_DIR="$REPO_DIR/build"

if test "$(uname -r)" != "$EXPECTED_KERNEL"; then
	echo "Refusing to build: running kernel is $(uname -r), expected $EXPECTED_KERNEL" >&2
	exit 1
fi
test -d "/lib/modules/$EXPECTED_KERNEL/build" || {
	echo "Missing Proxmox headers for $EXPECTED_KERNEL" >&2
	exit 1
}

mkdir -p "$BUILD_DIR"
for file in r8169_main.c r8169_firmware.c r8169_firmware.h r8169.h r8169_phy_config.c r8169_leds.c; do
	curl --fail --location --retry 3 \
		"$BASE_URL/$file?h=$UBUNTU_TAG" \
		--output "$BUILD_DIR/$file"
done

(
	cd "$BUILD_DIR"
	sha256sum --check <<'CHECKSUMS'
8f3e7ba6f04c6d2f28d3bfb5b29d145530421d28f4dbe881fedb6042b0fa2b53  r8169_main.c
24f9397bab187dbdcf20918e86740081e2c44934b0427ca7902fa7ac773fa1b9  r8169_firmware.c
d3ccb59f6f0eefd714d1aa7e7b475b42c4951fcad12c1e241be0037f1955c94a  r8169_firmware.h
c54f143400923386a6710d968ac825ac9b89052670405be9a9476b4b63c2b77a  r8169.h
5b9cb2cfed393f944d32df804084899267d1a680f64e391be94de05f4aa4d6c3  r8169_phy_config.c
5157ea5569d23fe1e53bd879fe50867fad0a68d9bcc00d7cf28c8a49487a924d  r8169_leds.c
CHECKSUMS
)

cp "$REPO_DIR/Kbuild" "$BUILD_DIR/Kbuild"
patch --directory="$BUILD_DIR" --strip=1 < "$REPO_DIR/patches/r8169-fujitsu-1734-11ff-aspm.patch"
make -C "/lib/modules/$EXPECTED_KERNEL/build" M="$BUILD_DIR" clean
make -C "/lib/modules/$EXPECTED_KERNEL/build" M="$BUILD_DIR" modules

echo
modinfo "$BUILD_DIR/r8169.ko" | grep -E '^(filename|srcversion|vermagic):'
echo "Built $BUILD_DIR/r8169.ko"
