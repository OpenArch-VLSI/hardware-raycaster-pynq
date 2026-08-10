# Hardware Raycaster — PYNQ-Z2 Beginner Bring-Up Guide

This guide covers the entire process of bringing up the hardware raycaster on a TUL PYNQ-Z2 board, from unpacking the board to exploring the rendered 3D maze. No prior FPGA experience is assumed.

## 1. Prerequisites

- **Hardware required:**
  - TUL PYNQ-Z2 board.
  - A Micro-USB cable that supports data transfer (some cheap cables are power-only; you must use one that carries data).
  - An HDMI cable.
  - A monitor or TV with an HDMI input.
  - **Power source:** Per the PYNQ-Z2 manual's Section 3 ("Power Supplies"), the board can be powered either directly via the Micro-USB cable, or from an external 7V-15V adapter plugged into the DC1 jack. You select the active power source using jumper J9. For most standard bring-ups, Micro-USB power is sufficient.
- **Software required:**
  - Vivado 2025.2 (this is the exact version that was used to synthesize and build the bitstreams for this project).
  - PYNQ-Z2 board files installed in Vivado.
  - *Driver Check:* When you plug in the board, your OS should recognize the Digilent USB-JTAG programming cable. (You can verify this in your OS Device Manager once connected).
- **Explicit Note:** You do **not** need a MicroSD card or an Ethernet cable for this bring-up. The raycaster design runs standalone directly in the FPGA's Programmable Logic (PL) fabric, with no operating system or processor boot sequence required.

## 2. Physical setup before power-on

Before connecting any cables, configure the physical jumpers on the board:
1. **Boot Mode Jumper (JP1):** Locate jumper JP1 (near the top-right of the main Zynq chip). Move the plastic jumper block to the **JTAG** position (per the manual's Section 4, "Boot Mode"). This forces the board to wait for a bitstream from your computer rather than attempting to boot from an SD card or QSPI flash.
2. **Power Jumper (J9):** Locate jumper J9 near the Micro-USB port. If you are powering the board via your computer's USB port, set this jumper to **USB**. If you are using an external wall adapter, set it to **REG**.
3. **Power OFF:** Ensure the main power switch (SW4) remains in the OFF position. The board should stay powered completely off until all cabling is complete.

## 3. Cabling

1. **USB Connection:** Plug the Micro-USB cable from your computer into the board's **PROG/UART** port (per the manual's "MicroUSB Port" section). This port handles both JTAG programming and power.
2. **HDMI Connection:** Connect your HDMI cable to the board, and the other end to your monitor. 
   - *HDMI Port Identification:* The PYNQ-Z2 has two physical HDMI ports. Based on the PYNQ-Z2 manual's Table 7 ("HDMI Pin Description"), this project's TMDS output pins (`L16`, `L17`, `K17`, `K18`, `K19`, `J19`, `J18`, `H18`) correspond exactly to the **J11 (source)** connector. Plug your cable into the physical port that corresponds to J11.
   - *Fallback:* Because neither the manual nor the schematic definitively guarantee specific silkscreen text on the physical board (like "TX" or "OUT"), you may not be certain which port is J11 visually. If your first attempt yields no signal on the monitor, trying the other HDMI port is a safe, expected troubleshooting step. Both HDMI ports are routed directly to the PL fabric (per the manual's "HDMI" section), so connecting to the "wrong" port cannot electrically damage the board or the monitor.

## 4. Power-on and first checks

Flip the power switch (SW4) to the ON position.
- **Expected Outcome:** The Red power LED (near the switch) should immediately turn on and stay solidly lit.
- **Expected Outcome:** The Green "DONE" LED (located near the Zynq chip) should **remain OFF**. This indicates that the FPGA is currently blank and ready to be programmed, which is exactly correct at this stage.

## 5. Opening Vivado and connecting to the board

1. Launch the Vivado 2025.2 application on your computer.
2. At the bottom of the "Flow Navigator" panel on the left side, click **Open Hardware Manager**.
3. A green banner will appear at the top of the Hardware Manager window. Click **Open target**, then select **Auto Connect**.
4. **Expected Outcome:** The GUI will update, and under the "Hardware" window tab, you should see your local computer, the JTAG programming cable (e.g., `Digilent/210512xxxxxx`), and the target device itself, named `xc7z020_1` (or similar).
5. **Troubleshooting:** If Vivado displays a "No hardware target found" dialog:
   - Verify the board is actually powered on (Red LED).
   - Verify your Micro-USB cable supports data.
   - Ensure you are plugged into the PROG/UART port, not a USB OTG port.

## 6. Flashing the color-bar bitstream first

We will test the physical HDMI connection by first loading a simpler bitstream that only outputs a color-bar test pattern (`TEST_PATTERN_MODE=1`). This proves the DVI/TMDS clocks and pins work perfectly, isolating them from the complex rendering logic of the actual game.

1. Right-click the `xc7z020_1` device in the Hardware window and select **Program Device...**.
2. A dialog box will appear. In the "Bitstream file" field, browse to exactly this path:
   `vivado/project_colorbar/hardware-raycaster-pynq-colorbar.runs/impl_1/pynq_z2_top.bit`
3. Click the **Program** button.
4. **Expected Outcome:** The progress bar will complete. In the Vivado "Tcl Console" tab at the bottom, you will see a literal message stating `Programming succeeded.` (e.g., `program_hw_devices: Time (s): ...` followed by `End of startup status: HIGH`).
5. **Expected Outcome:** The Green "DONE" LED on the physical board will immediately light up and remain solid.

## 7. Verifying color bars on the monitor

Turn your attention to the connected HDMI monitor.
- **Expected Outcome:** You should see three solid, vertical color bars (Red, Green, Blue) filling a 640x480 resolution screen. 
- **Troubleshooting:**
  - *No Signal / Black Screen:* Try the fallback from Step 3: move the HDMI cable to the other HDMI port on the PYNQ-Z2 board.
  - *EDID/DDC Caveat:* This specific FPGA design is a "blind" TMDS transmitter. It contains absolutely no DDC/EDID handshake logic. Some modern monitors may briefly show "No Signal" before locking on, or they may refuse to sync to an unknown source. If the DONE LED is green but the screen is black, try forcing a manual resync by turning the monitor off and on again, or try a standard 1080p TV instead of a computer monitor.
  
**Do not proceed to Step 8 until the color bars are confirmed and stable on your screen.**

## 8. Flashing the raycaster bitstream

Now that the physical video link is verified, we will load the main game bitstream (`TEST_PATTERN_MODE=0`).

1. Right-click the `xc7z020_1` device in Vivado's Hardware window again, and select **Program Device...**.
2. This time, browse to the main raycaster bitstream path:
   `vivado/project/hardware-raycaster-pynq.runs/impl_1/pynq_z2_top.bit`
3. Click the **Program** button.
4. **Expected Outcome:** The Tcl console will again report `Programming succeeded.` and the green DONE LED will remain solidly lit.

## 9. Confirming the raycaster output and controls

- **Expected Outcome:** Look at your monitor. Instead of flat color bars, you should now see a 3D raycasted maze environment. (There may be a brief, sub-second delay as the internal clock managers lock before the picture appears).
- **Interaction:** You can physically walk around the maze using the board's push buttons and slide switches. 

The following table confirms the exact pin mappings and functions for all ports used by the game:

**Table 1 — pynq_z2_top external ports:**
| Port | Direction | Width | PACKAGE_PIN | IOSTANDARD | Notes |
|---|---|---|---|---|---|
| sysclk | input | 1 | H16 | LVCMOS33 | |
| btn_i | input | 4 | btn_i[0]=D19, btn_i[1]=D20, btn_i[2]=L20, btn_i[3]=L19 | LVCMOS33 | BTN0: Forward, BTN1: Backward, BTN2: Rotate L, BTN3: Rotate R |
| sw_i | input | 2 | sw_i[0]=M20, sw_i[1]=M19 | LVCMOS33 | SW0: Strafe L, SW1: Strafe R |
| hdmi_out_hpd | input | 1 | R19 | LVCMOS33 | Unused internally |
| tmds_data_p | output | 3 | tmds_data_p[0]=K17, tmds_data_p[1]=K19, tmds_data_p[2]=J18 | TMDS_33 | |
| tmds_data_n | output | 3 | tmds_data_n[0]=K18, tmds_data_n[1]=J19, tmds_data_n[2]=H18 | TMDS_33 | |
| tmds_clk_p | output | 1 | L16 | TMDS_33 | |
| tmds_clk_n | output | 1 | L17 | TMDS_33 | |

## 10. Full troubleshooting appendix

- **JTAG not detected / "No hardware target found":** 
  - Ensure you are using a data-capable Micro-USB cable.
  - Verify your OS Device Manager sees the Digilent USB cable.
  - Ensure the board is powered on (Red LED).
  - Verify jumper JP1 is explicitly set to JTAG mode.
- **Programming failure (e.g., Vivado errors out during flashing):** 
  - The USB connection may have dropped or the power dipped. Reseat the USB cable firmly at both ends and try again.
- **Board powers on with no JTAG response:** 
  - The board might be hung attempting to boot from an empty SD card. Double check that JP1 is on JTAG and not SD.
- **DONE LED never lights:** 
  - The FPGA failed to configure. This is usually tied to a programming failure above. Try clicking Program Device again.
- **Color bars work but raycaster image is garbled/frozen:** 
  - Since the color bars worked, your HDMI physical link and cable are perfectly fine. A frozen raycaster image indicates that the rendering pipeline is working but the internal Finite State Machine (FSM) driving the game logic has locked up. Reprogram the board via Vivado to perform a hard reset on the logic. 
- **Monitor never syncs on either HDMI port (for Color Bars or Raycaster):** 
  - Due to the lack of EDID negotiation, your monitor may simply be incompatible with a raw TMDS source at 640x480. Attempt to use a standard 1080p television, which generally has far more lenient HDMI sync tolerances than modern high-refresh-rate PC monitors.
