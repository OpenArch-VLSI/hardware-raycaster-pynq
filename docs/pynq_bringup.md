# PYNQ-Z2 bring-up notes

## 1. Verified vs. not verified

| Item | Status | Evidence or next check |
|---|---|---|
| Keyboard-support bitstream can be programmed through Vivado JTAG | Verified by the user on the real board | User-provided real-board verification in this session; no hardware interaction was performed in this work. |
| BTN0–BTN3 and SW0–SW1 retain their prior behavior | Verified by the user on the real board | User-provided real-board verification in this session. Pin assignments are in the PYNQ-Z2 Reference Manual v1.0, §14. |
| SW1 screen blanking | Not reproduced during repeated/rapid flips and extended runtime; not proven fixed | User's real-board observation. No RTL changes were made. |
| microSD image and Windows partition view | Verified by the user | PYNQ-Z2 v3.1.1 image was flashed with balenaEtcher; Windows shows the approximately 129 MB FAT boot partition named PYNQ. The Linux partition is hidden from Windows as expected. |
| Linux boots from SD with JP1 set to SD | **To verify on the board** | Log in over serial; see §4. |
| Jupyter login page loads | **To verify on the board** | Open Jupyter at the address the board reports; see §4. |
| Direct Ethernet reaches 192.168.2.99 | **To verify on the board** | Run `ip -br addr` and the Windows link check. The address is an expected default, **to verify on the board**. |
| Root filesystem has free space | **To verify on the board** | Run `df -h` and `lsblk`; the board diagnostic reports root Size and Avail. |
| `evdev` is installed or installable | **To verify on the board** | Run `board_diagnose.sh`; installation requires internet access. |
| `pynq_controller.py` finds the keyboard, loads the overlay, and writes AXI GPIO | **To verify on the board** | Run `--check`, then run the controller; local tests do not exercise board hardware. |
| Game draws on HDMI with keyboard input | **To verify on the board** | Test on the PYNQ-Z2 with the monitor and keyboard attached. |

## 2. Verified hardware facts

| Fact | Source |
|---|---|
| JP1 selects MicroSD, Quad SPI, or JTAG boot. | PYNQ-Z2 Reference Manual v1.0, §4. |
| J9 selects the power source: pins 1–2 = REG; pins 2–3 = USB. | TUL schematic R12, p. 15; PYNQ-Z2 Reference Manual v1.0, §3. |
| Micro-USB J8 is the JTAG/UART port. FT2232HL channel A carries JTAG (ADBUS0–3); channel B carries UART (BDBUS0–1). | TUL schematic R12, p. 8; PYNQ-Z2 Reference Manual v1.0, §12. |
| USB Host is host-only through the TUSB1210 PHY on PS USB0 (MIO28–39). | PYNQ-Z2 Reference Manual v1.0, §§1, 8; TUL schematic R12, p. 7. |
| Ethernet PHY is Realtek RTL8211E-VL; reset is on MIO9 and interrupt on MIO10. | PYNQ-Z2 Reference Manual v1.0, §11; TUL schematic R12, pp. 5, 10. |
| PHY auto-negotiates after power-up without Zynq software. | PYNQ-Z2 Reference Manual v1.0, §11. |
| PL 125 MHz reference clock on H16 comes from the PHY; this clock is disabled while the PHY is held in reset. | PYNQ-Z2 Reference Manual v1.0, §5. |
| PS UART0 uses MIO14 (input) and MIO15 (output). | PYNQ-Z2 Reference Manual v1.0, §12, Table 6. |
| MicroSD slot SD1 is on SDIO0 (MIO40–47); Class 4 or better is recommended. | PYNQ-Z2 Reference Manual v1.0, §10. |
| Linux does not start in JTAG boot mode. | PYNQ-Z2 Reference Manual v1.0, §4 (boot-mode selection). |
| BTN0 D19, BTN1 D20, BTN2 L20, BTN3 L19; SW0 M20, SW1 M19. | PYNQ-Z2 Reference Manual v1.0, §14. |
| Current project HWH reports the keyboard GPIO instance as `axi_gpio_0`, base address `0x41200000`, and width 6. | `raycaster_overlay/hardware-raycaster-pynq.hwh`, `<MODULE ... MODTYPE="axi_gpio" INSTANCE="axi_gpio_0">`, `C_BASEADDR="0x41200000"`, and `C_GPIO_WIDTH="6"` (lines 167–174, 346–359). |

Reference sources: [PYNQ-Z2 Reference Manual v1.0 (PDF)](https://d2m32eurp10079.cloudfront.net/Download/pynqz2_user_manual_v1_0.pdf) and [TUL PYNQ schematic R12 (PDF)](https://dpoauwgwqsy2x.cloudfront.net/Download/TUL_PYNQ%20Schematic_R12.pdf). Section and page references above identify the fact within each source.

## 3. Windows steps

1. Insert the card. If Windows asks to format a drive, click **Cancel**. The visible PYNQ volume is the FAT boot partition; do not infer that the Linux partition is missing because Windows does not show it. (User-verified card view.)
2. Before removing the card, use **Eject** in Windows and wait for it to finish.
3. Open `ncpa.cpl`, select the PC's Ethernet adapter, open its IPv4 properties, and set:
   - IP address: `192.168.2.1`
   - Subnet mask: `255.255.255.0`
   - Default gateway: leave blank
4. After bring-up, return that adapter to automatic/DHCP addressing.
5. Run `tools\windows\check_link.ps1` to capture adapter status, addresses, ARP entries, and ping output. The expected board address `192.168.2.99` is **to verify on the board**; the PC's static address above is a bring-up setting, not proof that the board has that address.

## 4. Board steps

1. With board power disconnected, set JP1 to SD boot (JP1 selects MicroSD, Quad SPI, or JTAG boot; Reference Manual v1.0, §4). Set J9 to USB (pins 2–3) or REG (pins 1–2) according to the chosen power source (TUL schematic R12, p. 15; Reference Manual §3).
2. Connect the microSD card, the J8 micro-USB cable to the PC for serial/JTAG, Ethernet directly to the PC, a USB keyboard to the USB Host port, and HDMI Out to the monitor. J8's JTAG/UART roles are documented in Reference Manual §12 and schematic R12 p. 8; USB Host is documented in Reference Manual §§1, 8.
3. Power on and **allow several minutes; the first boot may take longer**. Boot-time estimates are not specifications.
4. Open a serial terminal on the J8 UART. Expected serial settings—**to verify on the board**: 115200 baud, 8 data bits, no parity, 1 stop bit. Log in with the expected username `xilinx` and password `xilinx`, both **to verify on the board** (the [PYNQ v3.1 setup guide](https://pynq.readthedocs.io/en/v3.1/getting_started/pynq_sdcard_getting_started.html) documents these defaults).
5. Run `ip -br addr` on the board. Open Jupyter at the address the board reports. The expected direct-link address `192.168.2.99` and Jupyter/Linux password `xilinx` are **to verify on the board**. The [PYNQ FAQ](https://pynq.readthedocs.io/en/latest/faqs.html) lists 192.168.2.99 as the default; this remains an expectation, not evidence of this board's configuration.
6. In Jupyter, upload these three project files into one folder: `hardware-raycaster-pynq.bit`, `hardware-raycaster-pynq.hwh`, and `pynq_controller.py` from `raycaster_overlay`. Keep the bit and HWH files together with the same base name.
7. In a serial shell, `cd` to that folder and run `python3 pynq_controller.py --check`. Press and release W, A, S, D, Q, and E; use Ctrl+C to stop. This mode checks keyboard events without loading the overlay or writing GPIO.
8. Run `python3 pynq_controller.py` to start the game input controller. This still needs board verification; no keyboard, network, or game behavior is claimed as working by these local checks.
9. To collect diagnostics, also upload `board_diagnose.sh` into the project folder, then run `bash board_diagnose.sh` as user `xilinx` in Jupyter Terminal or serial console. (It is separate from the three game files.)

## 5. Troubleshooting

| Symptom | Check | Likely cause | Action |
|---|---|---|---|
| No serial text | Confirm J8 is connected and terminal settings are 115200 8-N-1 (**to verify on the board**); confirm JP1 selects SD. | Wrong port/settings, no power, or boot mode is not SD. | Check the cable/terminal selection, J9 power selection and JP1. In JTAG boot mode Linux does not start (Reference Manual §4). |
| Boot text but no login | Watch for more boot output; allow several minutes, with extra time on first boot. | Boot still in progress or boot/root filesystem problem. | Wait, then collect serial output and run the diagnostic after a prompt appears. |
| Login works but no `192.168.2.99` | Run `ip -br addr` and `ip route`; inspect all IPv4 addresses. | Linux may have another address or wired networking may be unconfigured/down. | Use the reported address for Jupyter; include `board_diagnose.sh` and Windows check output. Address `192.168.2.99` is an expected default, **to verify on the board**. |
| A different address appears | Compare board `ip -br addr` output with PC adapter IPv4 address. | DHCP or another board network configuration assigned a different address. | Open Jupyter at the address the board reports; do not assume the historical default. |
| Link up but ping fails | Run `arp -a`, `ping`, and `tools\windows\check_link.ps1`; on board check `ip -br addr`, `ip route`, interface state, and `ss -ltn`. | Link negotiation alone does not prove Linux has the expected IP or that a service is listening. | Keep the conclusion open until board output identifies the address and service state. Ethernet PHY auto-negotiation is hardware behavior independent of Zynq software (Reference Manual §11). |
| Keyboard not found | Run `ls -l /dev/input`, import `evdev`, and run controller `--check`. | Keyboard not enumerated, `evdev` absent, or permissions prevent opening the device. | Connect to USB Host (host-only, Reference Manual §§1, 8); if permission is denied run the controller with `sudo`. If absent, `pip3 install evdev` requires board internet access. |
| Root filesystem nearly full | Run `df -h /` and `lsblk -o NAME,SIZE,FSTYPE,MOUNTPOINT`. | Expansion may not have occurred, or filesystem may have no free space. | Record output; do not resize manually. The expected first-boot expansion is not guaranteed. |

## 6. Corrections to earlier statements

1. The Ethernet cable does not supply the FPGA clock. The on-board PHY generates the 125 MHz reference on pin H16 (PYNQ-Z2 Reference Manual v1.0, §5).
2. PYNQ is expected to expand the Linux partition to fill the card on first boot, but this is not guaranteed. The [PYNQ rootfs-full forum thread](https://discuss.pynq.io/t/pynq-rootfs-full/1430) reports a root filesystem at about 5.8 GB with no free space; its report reinforces checking rather than assuming the expansion succeeded. Check with `df` and `lsblk`; this board's root capacity is **to verify on the board**.
3. Boot times such as “1–2 minutes” are estimates, not specifications. Allow several minutes; the first boot may be longer.
4. In JTAG boot mode, Linux does not start. Keyboard input requires JP1 set to SD (PYNQ-Z2 Reference Manual v1.0, §4).

## 7. Things not to do

- Do not format, partition, or resize the card by hand. The user-provided bring-up notes report a kernel panic after a GParted expansion. A separate [PYNQ rootfs-full forum thread](https://discuss.pynq.io/t/pynq-rootfs-full/1430) documents a full root filesystem and manual GParted resizing. Use `df` and `lsblk` to inspect capacity instead.
- Do not copy project files onto the Windows-visible PYNQ drive. It is the FAT boot partition and is not the board's project workspace.
- Do not remove the card while the board is powered on. Shut down the board first, then remove the card.





