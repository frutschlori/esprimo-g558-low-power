# 3 W Proxmox on a used Fujitsu Esprimo G558

![Fujitsu Esprimo G558](docs/images/Esprimo_G558.png)

A small, hardware-specific r8169 patch and guarded boot setup that reduced a Fujitsu Esprimo G558 from roughly **6–7 W to about 3 W at the wall** while running Proxmox VE.

This machine cost me **69 € used** from a commercial eBay seller in Germany (July 2026) and came with an Intel Core i3-9100, 8 GB RAM and a 256 GB NVMe SSD. That makes it an unusually capable basis for a small homelab server running a couple of VMs and containers such as Home Assistant, EVCC and Grafana, while offering Raspberry-Pi-like idle power, x86 performance, replaceable storage and inexpensive second-hand availability. Due to RAM-rich SBC configurations becoming disproportionately expensive these days, refurbished office mini PCs like this might be a great alternative for a fraction of the price.

![Shelly Plug S showing 3 W](docs/images/Shelly_Screenshot.png)

## What this solves

The onboard RTL8111G can prevent the Intel package from entering deep idle states. Upstream r8169 intentionally treats ASPM as unsafe for this older MAC generation because some combinations suffer network failures or system hangs.

Forcing only the two PCIe L1 bits did reach 3–4 W here, but produced a flood of corrected `BadDLLP` errors. The patch in this repository narrowly allowlists only:

- Realtek MAC version 40 (RTL8168g/RTL8111g);
- subsystem vendor/device `1734:11ff`;
- the tested Proxmox kernel source and ABI.

This lets r8169 configure the NIC's internal ASPM controls before PCIe L1 is enabled. A second finding was essential: endpoint **ClockPM must remain disabled** on this particular machine. The resulting setup retains normal autonegotiation and a 1 Gbit/s link, reaches deep package PC7/PC8 states, passed a traffic-to-idle transition test and stopped accumulating AER errors.

## Exact tested platform

| Component | Tested value |
| --- | --- |
| Computer | Fujitsu Esprimo G558 |
| Mainboard | Fujitsu D3654-C1 |
| BIOS | V5.0.0.13 R1.39.0 for D3654-C1x |
| CPU | Intel Core i3-9100 |
| NIC | RTL8111/8168, `10ec:8168`, revision `0c` |
| PCI subsystem | `1734:11ff` |
| Proxmox kernel | `7.0.14-8-pve` |
| Kernel source tag | `Ubuntu-7.0.0-28.28i3` |
| Patched srcversion | `0DD78819EEED31096AACE04` |

## Important warning

This installs a locally built, unsigned kernel module. A mistake or incompatible board can cause PCIe errors, loss of networking, kernel hangs or boot failure. Keep local console access and a bootable rescue system. Secure Boot must permit the unsigned module. Do not install the module on another kernel or expand the PCI ID allowlist without repeating the guarded tests.

The repository deliberately refuses unknown kernels and PCI subsystem IDs. A kernel update falls back outside the tested setup until the patch is ported and retested.

## Build

Run these commands directly on the Proxmox host:

```bash
apt install build-essential curl patch proxmox-headers-$(uname -r)
git clone <repository-url>
cd esprimo-g558-low-power
./scripts/fetch-build.sh
```

The build script downloads only the six r8169 source files from Canonical's exact `Ubuntu-7.0.0-28.28i3` tag, verifies their SHA-256 checksums, applies the narrow patch and compiles against the running Proxmox headers. No prebuilt kernel module is published.

## Install

Read the warning above, then:

```bash
sudo ./scripts/install.sh
sudo reboot
```

The installer:

1. verifies kernel, PCI IDs and module srcversion;
2. preserves the package's original r8169 module;
3. installs the patched module for only `7.0.14-8-pve`;
4. regenerates that kernel's initramfs;
5. enables a systemd service that keeps normal Ethernet autonegotiation, disables endpoint ClockPM and enables PCIe L1;
6. allows a five-second PCIe settle phase, then watches AER counters and gateway reachability for two minutes, disabling the optimization if either becomes unhealthy.

## Verify

```bash
./scripts/diagnose.sh
systemctl status pvbox-r8169-aspm.service
journalctl -u pvbox-r8169-aspm.service -b
powertop
```

Expected link-control values on the tested machine are:

```text
root 00:1d.0: 0c42
NIC  02:00.0: 0042
```

Watch both `TOTAL_ERR_COR` counters over time. A corrected error is not automatically catastrophic, but an increasing counter means this configuration is not clean enough to keep. Finally, measure at the wall; software estimates cannot prove whole-system consumption.

## Disable or uninstall

Disable L1 immediately without removing files:

```bash
sudo /usr/local/sbin/pvbox-r8169-aspm disable
```

Restore the saved stock module and rebuild the initramfs:

```bash
sudo ./scripts/uninstall.sh
sudo reboot
```

## Results and background

See [docs/TEST-NOTES.md](docs/TEST-NOTES.md) for the failed and successful combinations. [CLAUDE.md](CLAUDE.md) is a compact reproduction/runbook file for future maintenance or an AI coding agent.

The relevant upstream history includes the original [r8169 ASPM power-saving work](https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git/commit/?id=a99790bf5c7f3d68d8b01e015d3212a98ee7bd57) and the later [safety restriction](https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git/commit/?id=cf2ffdea0839398cb0551762af7f5efb0a6e0fea). Please treat the restriction as a warning, not an inconvenience.

## License

GPL-2.0-only, matching the Linux kernel driver being patched. Contributions and results from the exact same Fujitsu subsystem are welcome—especially long-running AER data, BIOS version and wall-power measurements.
