# Hardware Raycaster (PYNQ-Z2 Port)

[![Status](https://img.shields.io/badge/Status-Active-success?style=flat-square)](https://github.com/OpenArch-VLSI/hardware-raycaster-pynq)
[![Platform](https://img.shields.io/badge/Platform-Xilinx%20Zynq--7000-blue?style=flat-square)](https://www.xilinx.com/products/silicon-devices/soc/zynq-7000.html)
[![Board](https://img.shields.io/badge/Board-PYNQ--Z2-orange?style=flat-square)](http://www.pynq.io/board.html)
[![Language](https://img.shields.io/badge/Language-SystemVerilog-blueviolet?style=flat-square)](https://en.wikipedia.org/wiki/SystemVerilog)
[![Toolchain](https://img.shields.io/badge/Toolchain-Vivado-red?style=flat-square)](https://www.xilinx.com/products/design-tools/vivado.html)
[![License](https://img.shields.io/badge/License-MIT-green?style=flat-square)](LICENSE)

This is a port of m-byte918's [hardware_raycast](https://github.com/m-byte918/hardware_raycast) project to the Digilent/TUL PYNQ-Z2 (Xilinx Zynq-7020) board. It's a fully hardware-accelerated 3D raycasting engine (like Wolfenstein 3D) running directly on the FPGA logic, no soft-core processor needed.

The original project was written for Gowin FPGAs. I've ported this over to Xilinx 7-series by replacing the vendor-specific IPs with native Xilinx primitives. 

### What's Changed
* Swapped out the Gowin PLLs and serializers for Xilinx `MMCME2_ADV`, `OBUFDS`, and `OSERDESE2` cascades for the HDMI TMDS output.
* Added a dual-mode setup in the top module (`pynq_z2_top.sv`). You can now switch between the full raycaster engine and a simple Color Bar test pattern using the `TEST_PATTERN_MODE` parameter.
* Moved completely away from tracking Vivado GUI `.xpr` files. The project is now entirely script-based using Tcl.
* Fully constrained for the PYNQ-Z2's 125 MHz oscillator, buttons, switches, and HDMI TX.

### Resource Utilization
Just as a heads-up, if you build the Color Bar diagnostic mode, it uses barely any logic (around 153 Slice LUTs and 77 Registers, which is < 1% of the Zynq-7020). The full raycaster mode takes up significantly more and uses BRAM for texture mapping. 

### Project Structure
* `constraints/` : XDC constraints for the PYNQ-Z2 board.
* `docs/` : Documentation and timing/utilization reports.
* `rtl/` : The SystemVerilog source files (including the Xilinx-specific DVI modules).
* `vivado/` : Build scripts to generate the project.

### Building it
You'll need Xilinx Vivado (I tested it on v2025.2, but older versions should be fine too). 

I highly recommend building the color bar test pattern first just to make sure your HDMI link and monitor are happy:
1. Open a Vivado Tcl Shell.
2. Navigate to the `vivado/` folder in this repo.
3. Run `source build_colorbar.tcl`.
4. Grab the bitstream from `vivado/project_colorbar/hardware-raycaster-pynq-colorbar.runs/impl_1/pynq_z2_top.bit`.

Once you've verified the HDMI output works, you can build the main game engine:
1. In the same `vivado/` folder, run `source build.tcl`.
2. Grab the bitstream from `vivado/project/hardware-raycaster-pynq.runs/impl_1/pynq_z2_top.bit`.

### Hardware Setup
Power up your PYNQ-Z2, connect a monitor to the HDMI TX port, and use the MicroUSB port to program the bitstream via Vivado Hardware Manager. 

Both bitstreams have simulated correctly and passed implementation with clean timing. Physical testing is still ongoing, so let me know if you run into issues!

### Documentation
If you're curious about how the port was done, check out the [Implementation Guide](docs/implementation_guide.md) and [Porting Notes](docs/porting_notes.md).

### Credits
Huge thanks to [m-byte918](https://github.com/m-byte918) for creating the original hardware raycaster!

