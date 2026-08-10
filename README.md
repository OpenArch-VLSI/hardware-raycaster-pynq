# Hardware Raycaster (PYNQ-Z2 Port)

This is a port of the [hardware_raycast](https://github.com/m-byte918/hardware_raycast) project to the Digilent/TUL PYNQ-Z2 (Xilinx Zynq-7020) board.

## Current Status
- The RTL has been fully adapted for Xilinx 7-series.
- Gowin-specific IP (rPLL, CLKDIV, TLVDS_OBUF, shift register serializer) has been replaced with Xilinx primitives (`MMCME2_ADV`, `OBUFDS`, `OSERDESE2` Master/Slave cascade).
- A top-level module (`pynq_z2_top.sv`) includes both the full raycaster logic and a **test pattern** (Color Bars) mode, switchable via the `TEST_PATTERN_MODE` parameter.
- Constraints (`pynq-z2.xdc`) are fully defined for the 125 MHz clock, buttons, switches, and HDMI TX.
- A Vivado non-project batch build script (`vivado/build.tcl`) is included.
- **Both the raycaster and color-bar bitstreams have been built and simulated clean in Vivado, but are not yet tested on physical hardware.**

## Next Steps

1. **Test on Hardware:**
   - Power on the PYNQ-Z2 board.
   - Connect an HDMI monitor to the HDMI TX port.
   - Flash the color-bar bitstream (`vivado/project_colorbar/hardware-raycaster-pynq-colorbar.runs/impl_1/pynq_z2_top.bit`) first to verify the DVI/TMDS link.
   - If successful, flash the main raycaster bitstream (`vivado/project/hardware-raycaster-pynq.runs/impl_1/pynq_z2_top.bit`) to render the game!

See `docs/porting_notes.md` for a detailed log of all porting decisions and architectural changes.
