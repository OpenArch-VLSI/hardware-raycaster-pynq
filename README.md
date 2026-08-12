# Hardware Raycaster (PYNQ-Z2 Port)

![Status](https://img.shields.io/badge/Status-Active-success)
![Platform](https://img.shields.io/badge/Platform-Xilinx%20Zynq--7000-blue)
![Board](https://img.shields.io/badge/Board-PYNQ--Z2-orange)
![License](https://img.shields.io/badge/License-MIT-green)

This is a port of the [hardware_raycast](https://github.com/m-byte918/hardware_raycast) project to the Digilent/TUL PYNQ-Z2 (Xilinx Zynq-7020) FPGA board. It implements a fully hardware-accelerated 3D raycasting engine (similar to Wolfenstein 3D) running directly on programmable logic.

## 🚀 Features

- **Fully adapted RTL for Xilinx 7-series FPGAs.**
- **Native Xilinx Primitives:** Gowin-specific IPs have been completely replaced with Xilinx native primitives (`MMCME2_ADV`, `OBUFDS`, `OSERDESE2` Master/Slave cascade) for HDMI TMDS output.
- **Dual Mode Operation:** The top-level module (`pynq_z2_top.sv`) includes both the full raycaster engine and a **Test Pattern** (Color Bars) mode, switchable via the `TEST_PATTERN_MODE` parameter.
- **Script-Based Flow:** The project uses a Vivado script-based build system (`build.tcl` and `build_colorbar.tcl`), eliminating the need to track binary `.xpr` project files in version control.
- **Clean Timing & Utilization:** Fully constrained (`pynq-z2.xdc`) for the 125 MHz system clock, buttons, switches, and HDMI TX. Check `docs/timing_summary.rpt` and `docs/utilization.rpt` for detailed metrics.

## 🛠️ Build Instructions

This project requires **Xilinx Vivado**. It uses a pure Tcl-based flow to generate the bitstream.

### Building the Raycaster
To build the main hardware raycaster bitstream:
1. Open Vivado Tcl Shell or Vivado GUI.
2. Navigate to the `vivado/` directory.
3. Run the build script:
   ```tcl
   source build.tcl
   ```
4. The generated bitstream will be located at `vivado/project/hardware-raycaster-pynq.runs/impl_1/pynq_z2_top.bit`.

### Building the Color Bar Test Pattern
To build the HDMI color bar test pattern (useful for HDMI bring-up and debugging):
1. Navigate to the `vivado/` directory.
2. Run the colorbar build script:
   ```tcl
   source build_colorbar.tcl
   ```
3. The generated bitstream will be located at `vivado/project_colorbar/hardware-raycaster-pynq-colorbar.runs/impl_1/pynq_z2_top.bit`.

## 🎮 Hardware Testing & Bring-up

1. Power on the PYNQ-Z2 board and connect an HDMI monitor to the **HDMI TX** port.
2. Flash the **color-bar bitstream** first to verify the DVI/TMDS link and monitor compatibility.
3. If successful, flash the **main raycaster bitstream** to render the game!
4. *Note: Both bitstreams have been simulated and implemented with clean timing, but physical hardware testing is ongoing.*

## 📖 Documentation

- **[Implementation Guide](docs/implementation_guide.md):** Detailed guide on the architecture and Vivado implementation.
- **[Porting Notes](docs/porting_notes.md):** A detailed log of all porting decisions, architectural changes, and clocking structures.
