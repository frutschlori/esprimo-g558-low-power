# Reproducing the PVBox ASPM setup

This file is the short operator/agent runbook. Read `README.md` before changing a machine.

## Known-good target

- Fujitsu Esprimo G558, mainboard D3654-C1
- Intel Core i3-9100
- Realtek RTL8111G (`10ec:8168`, revision `0c`)
- PCI subsystem `1734:11ff`
- Proxmox VE kernel `7.0.14-8-pve`
- Ubuntu kernel source tag `Ubuntu-7.0.0-28.28i3`
- Patched module srcversion `0DD78819EEED31096AACE04`
- Stock module srcversion `997888E1ECA4EA2C2C90B45`

Do not reuse the binary module on another kernel. Do not broaden the PCI ID allowlist without a fresh guarded test.

## Reproduction

```bash
apt install build-essential curl patch proxmox-headers-$(uname -r)
./scripts/fetch-build.sh
sudo ./scripts/install.sh
sudo reboot
./scripts/diagnose.sh
```

After reboot, verify:

- loaded srcversion is `0DD78819EEED31096AACE04`;
- root/NIC `LnkCtl` values are `0c42` and `0042`;
- link is autonegotiated at 1 Gbit/s and up;
- AER totals do not increase;
- `powertop` reports a deep package state, typically PC7 or PC8 on the tested host;
- wall power is measured independently.

## Why all three settings matter

The upstream driver disables ASPM management for this older MAC generation. Merely setting PCIe L1 after probe caused continuous corrected PCIe errors. The narrow driver patch lets r8169 configure its internal ASPM/ClkReq controls first. PCIe L1 is then enabled on endpoint and root port, while endpoint ClockPM remains disabled. On the tested host that removed the remaining replay timeout and reduced idle wall power from 6–7 W to about 3 W.

## Safety and rollback

The service leaves a healthy autonegotiated PHY link untouched and waits up to twenty seconds for it to become ready. After enabling PCIe L1, it takes its AER baseline following a five-second settle period, then watches AER totals and gateway reachability for two minutes. On any later error it disables L1 without changing the negotiated Ethernet link and creates `/var/lib/pvbox-r8169-aspm/disabled`.

Re-arm after diagnosis:

```bash
sudo /usr/local/sbin/pvbox-r8169-aspm arm
sudo systemctl restart pvbox-r8169-aspm.service
```

Full rollback:

```bash
sudo ./scripts/uninstall.sh
sudo reboot
```

Kernel upgrades intentionally fall outside the allowlist. Port the patch against the new distribution source, rebuild, and repeat a guarded live test before updating the constants and installer.
