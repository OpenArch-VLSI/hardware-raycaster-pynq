# Hardware Raycaster — PYNQ-Z2 Beginner Bring-Up Guide

Start with the three-colour test pattern to check the video connection. Then load the game and use the board controls to check movement. Both builds target the PYNQ-Z2's Zynq-7020 (`xc7z020clg400-1`).

## 1. Create the Vivado projects

Use a Vivado shell that can find the PYNQ-Z2 board definition `tul.com.tw:pynq-z2:part0:1.0`. From the repository root, run the following in PowerShell. Each command starts a separate Vivado session. Both build scripts recreate their respective project with `-force`.

```powershell
cd vivado
vivado -mode batch -source build_colorbar.tcl
vivado -mode batch -source build.tcl
```

Read the synthesis, implementation and bitstream results in your own run. The main script requests the utilization and timing reports in `docs` and exports `hardware-raycaster-pynq.xsa` at the repository root. The colour-bar reports go into its own project directory. To inspect the saved main project, run `vivado -mode gui -source open_gui.tcl` from the same shell.

## 2. Check the picture

Connect a monitor to HDMI TX and a data-capable Micro-USB cable to the board's programming port. Power on the board. In Vivado Hardware Manager, choose **Open Target**, then **Auto Connect**. Right-click the Zynq device and choose **Program Device**. The paths below start at the repository root.

| Check | Bitstream after generation | What to look for |
| --- | --- | --- |
| Colour bars | `vivado/project_colorbar/hardware-raycaster-pynq-colorbar.runs/impl_1/pynq_z2_top.bit` | Red, green and blue vertical bands, from left to right |
| Game | `vivado/project/hardware-raycaster-pynq.runs/impl_1/pynq_z2_top.bit` | Textured walls, a grass floor, blue sky, a round mini-map at top left and an FPS and position panel at top right |

The `TEST_PATTERN_MODE` parameter selects the picture. Its default is 0 for the game. The diagnostic script sets it to 1. Both use the same video transmitter. The design requests 640 × 480 active pixels at about 59.5 Hz from a 25 MHz pixel clock. LED0 shows whether the clock manager has locked. If the monitor is blank, check LED0, the selected bitstream, the HDMI TX connection and the monitor input.

## 3. Try the controls

Start with both slide switches off. Hold BTN0 to walk forward and BTN2 to turn left. Watch the integer X and Y coordinates on the panel as you cross cell boundaries. The reset position is (30.5, 15.5), facing along negative X. A wall can block a step.

| Action | Board | Keyboard | Gamepad |
| --- | --- | --- | --- |
| Walk forward / backward | BTN0 / BTN1 | W / S | Left stick up / down |
| Turn left / right | BTN2 / BTN3 | A / D | Right stick left / right |
| Strafe left / right | SW0 / SW1 | — | L1 / R1 |
| Sprint forward | — | Hold Left Shift with W | R2 with forward input |
| Toggle first / third person | — | Press V | `BTN_NORTH` |
| Orbit between rear and front views | — | Press C | `BTN_EAST` |

Keyboard and gamepad input require the board-side controller and a matching bitstream and hardware handoff. Follow the [PYNQ bring-up guide](pynq_bringup.md).

## 4. Trace the board pins

Use this table when comparing the top-level signals with the XDC. Entries for buses are in increasing bit order.

| Signal | Package pins | Role |
| --- | --- | --- |
| `sysclk` | H16 | 125 MHz input, constrained to an 8 ns period |
| `led0_o` | R14 | MMCM lock indicator |
| `btn_i` | D19, D20, L20, L19 | Four movement buttons |
| `sw_i` | M20, M19 | Two strafe switches |
| `tmds_data_p` / `tmds_data_n` | K17/K18, K19/J19, J18/H18 | Blue, green and red differential pairs |
| `tmds_clk_p` / `tmds_clk_n` | L16/L17 | Forwarded pixel clock |
| `hdmi_out_hpd` | R19 | Hot-plug input, unused by the video logic |

The TMDS pairs use `TMDS_33`. The remaining pins use `LVCMOS33`. See the [board constraints](../constraints/pynq-z2.xdc).
