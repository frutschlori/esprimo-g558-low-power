# Test notes

These are wall-power and behavior observations from one Fujitsu Esprimo G558. They are not laboratory measurements and may vary with RAM, NVMe, firmware, PSU, peripherals and measuring device.

| Configuration | Package state | Wall power | PCIe behavior |
| --- | --- | ---: | --- |
| Fresh/tuned Proxmox, stock r8169 | mostly PC3 | 6–7 W | clean, L1 disabled |
| PCIe L1 forced only with `setpci` | deep state | 3–4 W | unusable: roughly 13,700 BadDLLP/s |
| Patched r8169, L1, ClockPM enabled | deeper state | low | one BadTLP/BadDLLP/replay timeout after about 55 s |
| Patched r8169, 100 Mbit/s, L1, ClockPM disabled | about 88% PC8 in a 20 s sample | about 3 W | no new AER errors during idle and a 500-packet transition test |
| Patched r8169, 1 Gbit/s autonegotiation, L1, ClockPM disabled | 86.0–87.7% PC7 in short samples | 3–4 W | 500/500 packets and no new AER errors |

The stable configuration used PCIe `LnkCtl` values `0c42` at root port `00:1d.0` and `0042` at endpoint `02:00.0`. The endpoint value matters: `0142` leaves ClockPM enabled and was not stable on this machine.

The earlier boot service forced a PHY change from 1 Gbit/s to 100 Mbit/s and produced one immediate corrected transition event at each side of the PCIe link. Because 1 Gbit/s proved equally stable and reached the same deep package states, the final service leaves normal autonegotiation untouched and changes only the PCIe power-management settings. On its first fresh boot, the simplified service negotiated 1 Gbit/s and enabled L1 with AER remaining at `0/0` before and after the settle phase.

During the earlier forced-100-Mbit reboot validation, the service completed its two-minute watch successfully and a 15-second Powertop sample showed 85.4% package PC7. With the final 1-Gbit autonegotiation service, the two-minute boot watch also passed; a subsequent 15-second sample showed 87.7% package PC7 and AER remained at `0/0`.

The upstream r8169 restriction exists for good reason: older Realtek devices have caused random device stops and system hangs on some machines. This repository is a narrow hardware-specific experiment, not a claim that ASPM is safe for all RTL8111/8168 devices.
