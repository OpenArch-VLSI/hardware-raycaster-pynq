<div align="center">

# 🎮 Hardware Raycaster (PYNQ-Z2 Port)

**A Fully Hardware-Accelerated 3D Raycasting Engine Running on the PYNQ-Z2 FPGA**

[![Status](https://img.shields.io/badge/Status-Active-success?style=for-the-badge)](https://github.com/OpenArch-VLSI/hardware-raycaster-pynq)
[![Platform](https://img.shields.io/badge/Platform-Xilinx%20Zynq--7000-blue?style=for-the-badge)](https://www.xilinx.com/products/silicon-devices/soc/zynq-7000.html)
[![Board](https://img.shields.io/badge/Board-PYNQ--Z2-orange?style=for-the-badge)](http://www.pynq.io/board.html)
[![License](https://img.shields.io/badge/License-MIT-green?style=for-the-badge)](LICENSE)

</div>

---

## 📖 Overview

This repository hosts a port of the [hardware_raycast](https://github.com/m-byte918/hardware_raycast) project to the Digilent/TUL **PYNQ-Z2 (Xilinx Zynq-7020)** development board. It implements a fully hardware-accelerated 3D raycasting engine (similar to the classic *Wolfenstein 3D*) that runs natively on programmable logic without the need for a soft-core processor.

The original project was designed for Gowin FPGAs. This port replaces all vendor-specific IP with Xilinx 7-series primitives and introduces a modernized, script-based build flow in Vivado.

## ✨ Key Features

- **Xilinx Native Architecture:** Full transition from Gowin IPs to native Xilinx 7-series primitives. 
  - `MMCME2_ADV` used for robust clock generation and management.
  - `OSERDESE2` cascades used for 10:1 HDMI TMDS serialization.
  - `OBUFDS` for differential HDMI output.
- **Dual-Mode Operation:** Built-in hardware switchable modes.
  - **Raycaster Mode:** The full 3D game engine.
  - **Color Bar Mode:** A diagnostic test pattern generator for HDMI link verification, enabled via the `TEST_PATTERN_MODE` parameter.
- **Clean Script-Based Build Flow:** The repository relies entirely on `vivado/build.tcl` and `vivado/build_colorbar.tcl` scripts. No more large, messy `.xpr` files tracked in version control!
- **Optimized for 125 MHz:** Fully constrained system clock using the PYNQ-Z2's onboard 125 MHz oscillator (`pynq-z2.xdc`).

## 📊 Resource Utilization (Diagnostic Mode)

When built in the diagnostic *Color Bar* mode, the design is extremely lightweight, leaving the vast majority of the Zynq-7020 programmable logic available:

| Resource | Used | Available | Utilization |
|----------|------|-----------|-------------|
| Slice LUTs | 153  | 53,200 | ~0.29% |
| Slice Regs | 77 | 106,400 | ~0.07% |
| BRAM | 0 | 140 | 0.00% |
| DSPs | 0 | 220 | 0.00% |

*(Note: Full raycaster mode utilization will be significantly higher and utilize BRAMs for texture mapping).*

## 📁 Repository Structure

```text
hardware-raycaster-pynq/
├── constraints/          # XDC constraints for the PYNQ-Z2 board
├── docs/                 # Detailed documentation, timing/utilization reports
├── rtl/                  # SystemVerilog source files
│   ├── dvi/              # HDMI TMDS serialization modules (Xilinx specific)
│   └── pynq_z2_top.sv    # Top-level wrapper module
├── vivado/               # Vivado build automation scripts
│   ├── build.tcl         # Script to generate the full Raycaster project
│   └── build_colorbar.tcl# Script to generate the Color Bar diagnostic project
└── README.md             # You are here!
```

## 🛠️ Prerequisites

- **Hardware:** TUL PYNQ-Z2 board, HDMI cable, monitor, and MicroUSB for power/JTAG.
- **Software:** Xilinx Vivado (Tested with v2025.2, but should work on 2019.2+).

## 🚀 Quick Start (Building from Source)

The project completely avoids tracking Vivado GUI projects. Everything is generated via Tcl scripts.

### 1. Build the Color Bar Test Pattern (Recommended First Step)
To verify your HDMI link and monitor compatibility, build the test pattern first:
1. Open a Vivado Tcl Shell.
2. `cd` into the `vivado/` directory of the cloned repo.
3. Run: `source build_colorbar.tcl`
4. The generated bitstream will be located at `vivado/project_colorbar/hardware-raycaster-pynq-colorbar.runs/impl_1/pynq_z2_top.bit`.

### 2. Build the Main Raycaster Engine
Once HDMI output is verified:
1. Open a Vivado Tcl Shell.
2. `cd` into the `vivado/` directory.
3. Run: `source build.tcl`
4. The generated bitstream will be located at `vivado/project/hardware-raycaster-pynq.runs/impl_1/pynq_z2_top.bit`.

## 🎮 Hardware Setup & Execution

1. Power on the PYNQ-Z2 board and connect an HDMI monitor to the **HDMI TX** port.
2. Connect the MicroUSB cable to your PC for JTAG programming.
3. Open Vivado Hardware Manager and connect to the board.
4. Program the device with the bitstream generated in the steps above.

*Status Note: Both bitstreams have simulated correctly and pass implementation with clean timing. Physical testing is currently ongoing.*

## 📚 Documentation

For a deep dive into how this port was achieved, please check out:
- **[Implementation Guide](docs/implementation_guide.md):** Detailed guide on the architecture and Vivado implementation.
- **[Porting Notes](docs/porting_notes.md):** A detailed log of all porting decisions, IP replacements, and clocking structures.

## 🤝 Acknowledgments

- Massive thanks to **[m-byte918](https://github.com/m-byte918)** for the original `hardware_raycast` engine and logic design!
- Xilinx/AMD for Vivado and the 7-Series architecture.

## 📄 License

This project is licensed under the [MIT License](LICENSE).
