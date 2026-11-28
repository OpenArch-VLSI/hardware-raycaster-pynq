<div align="center">

# Hardware Raycaster on PYNQ-Z2

**Real-Time 3D Raycasting Game Engine in SystemVerilog on the AMD/Xilinx Zynq-7020 SoC**

[![Status](https://img.shields.io/badge/Status-Verified%20on%20Hardware-success?style=flat-square)](https://github.com/OpenArch-VLSI/hardware-raycaster-pynq)
[![Platform](https://img.shields.io/badge/SoC-Zynq--7020-blue?style=flat-square)](https://www.amd.com/en/products/adaptive-socs-and-fpgas/soc/zynq-7000.html)
[![Board](https://img.shields.io/badge/Board-TUL%20PYNQ--Z2-orange?style=flat-square)](https://www.pynq.io/board.html)
[![Language](https://img.shields.io/badge/HDL-SystemVerilog-blueviolet?style=flat-square)](rtl/)
[![PS Software](https://img.shields.io/badge/PS-Python%203%20%2B%20PYNQ%20v3.1.1-3776AB?style=flat-square)](pynq_controller.py)
[![Toolchain](https://img.shields.io/badge/Vivado-2025.2-red?style=flat-square)](vivado/build.tcl)
[![License](https://img.shields.io/badge/License-Apache%202.0-green?style=flat-square)](LICENSE)

</div>

---

## Overview

This repository implements a real-time, Wolfenstein 3D-style hardware raycasting game engine on the **TUL PYNQ-Z2** (`xc7z020clg400-1`). Every pixel of the **640 x 480 @ ~60 Hz** HDMI/DVI video stream is computed directly in **Programmable Logic (PL)** with no CPU framebuffer rendering.

The system uses a clean **PS-PL hardware/software partition**:

- **Programmable Logic (PL):** Performs per-column Digital Differential Analyzer (DDA) ray traversal, 16-cycle Newton-Raphson reciprocal calculation, textured wall rendering with orientation shading, perspective grass floor casting, heading-tracked sky and sun rendering, third-person camera orbit with an animated character sprite, a rotating textured mini-map, a live FPS/position HUD, and native 7-series TMDS serialization.
- **Processing System (PS):** Runs PYNQ Linux on the dual-core ARM Cortex-A9, where [`pynq_controller.py`](pynq_controller.py) reads USB keyboard and USB gamepad events via Linux `evdev` and writes a 9-bit control state word over `M_AXI_GP0` into an `axi_gpio` IP core. Inside the PL, these bits are 2-FF synchronized and OR-combined with the debounced on-board push-buttons and slide switches.

---

## Key Features

- **Hardware DDA Raycasting Engine (`dda.sv`, `column_calc.sv`, `newton_inv.sv`, `render.sv`):**
  - Casts 640 rays per frame across a **32 x 32** tile map (`map.mem`) with double-buffered per-column storage (`2 x 640` entries) for tear-free frame updates.
  - Replaces costly hardware division with an **8-iteration (16-cycle) fixed-point Newton-Raphson reciprocal** unit to project perpendicular wall distances into column heights without fisheye distortion.
  - Renders **7 compressed 32 x 32 wall textures** (4-bit texel codes mapped through 15-color per-texture palettes in `recode_lut.mem`) with half-brightness side shading for depth cues.
- **Perspective Grass Floor & Dynamic Sky (`floor_renderer.sv`, `view_heading.sv`, `sky_renderer.sv`):**
  - Dual-path Q16 perspective floor renderer (4-stage row-distance LUT pipeline + 6-stage per-pixel affine stepper) sampling a **128 x 128 24-bit RGB grass texture** (`floor_grass.mem`) in Block RAM.
  - Frame-locked `atan` heading calculator (1024 angular units/turn) driving a procedural sky (`#3CB4E6`) with a sun and halo that track camera rotation smoothly.
- **First-/Third-Person Camera, 180-Degree Orbit & Character Sprite (`raycast_top.sv`):**
  - Press `V` (or gamepad North button) to toggle between first-person view and a wall-collision-aware **third-person camera** pulled 1.5 cells behind the player.
  - Press `C` (or gamepad East button) to smoothly orbit the camera 180 degrees to face the character from the front.
  - Displays a **6-frame, 99 x 185, 4-bit palettized character sprite** (`sprite_frames.mem`, `sprite_pal.mem`) with walk/sprint leg-cycle animation and +/-24 px horizontal strafe lean.
- **Cycle-Aligned Hardware HUD Overlays (`DEL_CYCLES = 6`):**
  - **Rotating Textured Mini-Map:** 128 px circular radar in the top-left corner rotated to the player's heading, using pre-filtered 8 x 8 wall tiles (`mm_tex8.mem`), a 2 px white border ring, and a 9 x 9 player arrow.
  - **Debug Panel (`debug_overlay.sv`):** 116 x 40 beveled stone HUD in the top-right corner using a 2x scaled 5 x 7 bitmap font with drop shadow to display hardware-measured **FPS** and **(X, Y)** grid coordinates.
- **Wall-Sliding Physics & Multi-Device Input (`position.sv`, `rotation.sv`, `pynq_controller.py`):**
  - Independent X/Y map collision checks allow smooth sliding along walls; rounded fixed-point steps eliminate forward/backward drift; sprint doubles forward movement speed (`0.05` -> `0.10` cells/frame).
  - Supports **USB keyboard**, **USB gamepad**, and **on-board buttons/switches** simultaneously; key bindings can be remapped in Python without rebuilding the bitstream.
- **Native Xilinx 7-Series DVI/HDMI Output (`rtl/dvi/`):**
  - `MMCME2_ADV` synthesizes the **25 MHz** pixel clock and **125 MHz** DDR serial clock (1000 MHz VCO) from the 125 MHz board oscillator, feeding 10:1 Master/Slave cascaded `OSERDESE2` primitives and `OBUFDS` differential drivers. Includes a `TEST_PATTERN_MODE` parameter for standalone RGB color-bar HDMI diagnostics.

---

## System Architecture

### Top-Level PS-PL Partition (`pynq_z2_top.sv`)

```mermaid
flowchart TD
    subgraph EXT_IN["External Inputs & Clock"]
        USB_HID["USB Keyboard & Gamepad"]
        BOARD_IO["On-Board BTN0..3 & SW0..1"]
        SYSCLK["125 MHz Oscillator - Pin H16"]
    end

    subgraph ZYNQ_PS["Zynq-7020 Processing System - ARM Cortex-A9"]
        PYNQ_CTRL["pynq_controller.py - Linux evdev"]
        AXI_GPIO["AXI GPIO IP - axi_gpio_0 9-bit Output"]
        PYNQ_CTRL -->|M_AXI_GP0| AXI_GPIO
    end

    subgraph ZYNQ_PL["Zynq-7020 Programmable Logic - FPGA Fabric"]
        MMCM["MMCME2_ADV - 1000 MHz VCO"]
        CDC_PS["2-FF CDC Synchronizer"]
        DEB_IO["2-FF Sync & 16-bit Debouncer"]
        OR_MERGE["Control Signal OR Merge"]
        RAYCAST["raycast_top - 3D Engine & Overlays"]
        DVI_TX["dvi_top - TMDS & 10:1 DDR OSERDESE2"]
        TP_GEN["RGB Color-Bar Test Pattern"]
        OUT_MUX["Mode Mux - TEST_PATTERN_MODE"]

        MMCM -->|25 MHz pixel_clk| RAYCAST
        MMCM -->|25 MHz pixel_clk| DVI_TX
        MMCM -->|125 MHz serial_clk| DVI_TX
        CDC_PS --> OR_MERGE
        DEB_IO --> OR_MERGE
        OR_MERGE -->|9 Control Signals| RAYCAST
        DVI_TX -->|px_x, px_y, in_range| RAYCAST
        RAYCAST -->|24-bit RGB| OUT_MUX
        TP_GEN -->|24-bit RGB| OUT_MUX
        OUT_MUX --> DVI_TX
    end

    HDMI_SINK["HDMI Monitor - 640x480 @ 59.5 Hz"]
    LED_LOCK["LED0 - PLL Lock Status"]

    USB_HID --> PYNQ_CTRL
    AXI_GPIO -->|ps_keys_o 9-bit| CDC_PS
    BOARD_IO --> DEB_IO
    SYSCLK --> MMCM
    MMCM --> LED_LOCK
    DVI_TX -->|TMDS_33 Differential Pairs| HDMI_SINK
```

### Raycasting & 6-Cycle Lockstep Pixel Pipeline (`raycast_top.sv`)

Every visual layer is pipelined to align at **`t + 6` pixel clocks** (`DEL_CYCLES = 6`) so walls, floor, sky, character sprite, debug HUD, and mini-map compose without horizontal shift or tearing:

```mermaid
flowchart TD
    subgraph FRAME_CTRL["Per-Frame State Update - Triggered on frame_done"]
        CTRL_FSM["controls.sv - position.sv + rotation.sv"]
        CAM_ORBIT["3rd-Person Camera Pullback & 180-Deg Orbit"]
        VIEW_HDG["view_heading.sv - Frame-Locked atan 0..1023"]
        CTRL_FSM --> CAM_ORBIT
        CAM_ORBIT --> VIEW_HDG
    end

    MAP_ROM[("map.mem - 32x32 Grid BRAM")]
    CTRL_FSM -->|VBlank Collision Query| MAP_ROM
    MAP_ROM -->|wall_hit_i| CTRL_FSM

    subgraph COL_ENGINE["Per-Column Raycaster"]
        COL_CALC["column_calc.sv - Ray Setup & Height"]
        DDA_CORE["dda.sv - Grid Traversal FSM"]
        NR_INV["newton_inv.sv - 16-Cycle Reciprocal"]
        PING_PONG[("Ping-Pong Column Buffer - 2x640 RAM")]

        COL_CALC --> DDA_CORE
        COL_CALC --> NR_INV
        DDA_CORE -->|Active Ray Cell Query| MAP_ROM
        MAP_ROM -->|texture_i| DDA_CORE
        COL_CALC --> PING_PONG
    end

    CAM_ORBIT --> COL_CALC

    subgraph PIXEL_PIPES["6-Cycle Lockstep Pixel Pipelines - Output Aligned at t + 6"]
        WALL_PIPE["render.sv - 6-Stage Wall Texturing & Shading"]
        FLOOR_PIPE["floor_renderer.sv - Q16 Row LUT + Affine Grass"]
        SKY_PIPE["sky_renderer.sv - Flat Sky + Heading Sun"]
        SPRITE_PIPE["Sprite ROM + Palette + 4-Stage Delay"]
        HUD_DEBUG["debug_overlay.sv - Hardware FPS & X/Y Box"]
        HUD_MMAP["Rotating Circular Mini-Map - 8x8 Wall Tiles"]
    end

    PING_PONG --> WALL_PIPE
    CAM_ORBIT --> FLOOR_PIPE
    VIEW_HDG --> SKY_PIPE
    CTRL_FSM --> SPRITE_PIPE
    CTRL_FSM --> HUD_DEBUG
    CTRL_FSM --> HUD_MMAP

    SCENE_MUX["Scene Combiner - sky_mask & floor_mask"]
    PRIO_MUX["Priority Mux: 1. Mini-Map, 2. Debug HUD, 3. Sprite, 4. Scene"]

    WALL_PIPE --> SCENE_MUX
    FLOOR_PIPE --> SCENE_MUX
    SKY_PIPE --> SCENE_MUX
    SCENE_MUX --> PRIO_MUX
    SPRITE_PIPE --> PRIO_MUX
    HUD_DEBUG --> PRIO_MUX
    HUD_MMAP --> PRIO_MUX
```

### Clocking & Video Timing

| Signal / Parameter | Value | Details |
| :--- | :--- | :--- |
| **Reference Clock (`sysclk`)** | `125.0 MHz` | Pin `H16` (`LVCMOS33`), feeds `MMCME2_ADV` (`x8` -> `1000 MHz` VCO) |
| **Pixel Clock (`pixel_clk`)** | `25.0 MHz` | `VCO / 40` - drives all raycaster, HUD, and sync logic |
| **TMDS Serial Clock (`serial_clk`)** | `125.0 MHz` | `VCO / 8` - 5x DDR clock (`250 Mb/s` per lane) for 10:1 `OSERDESE2` |
| **Video Resolution & Refresh** | `640 x 480 @ 59.5 Hz` | Horizontal: `640 + 16 + 96 + 48 = 800` px; Vertical: `480 + 10 + 2 + 33 = 525` lines |
| **Clock Lock Indicator** | `LED0` (`R14`) | Lit high when `MMCME2_ADV` achieves lock |

---

## Controls & Input Mapping

All three input sources are active simultaneously (`OR`-combined in hardware):

| Action | GPIO Bit | USB Keyboard | USB Gamepad | On-Board PYNQ-Z2 |
| :--- | :---: | :---: | :--- | :--- |
| **Move Forward** | `0` | `W` | Left Stick Up | `BTN0` (`D19`) |
| **Move Backward** | `1` | `S` | Left Stick Down | `BTN1` (`D20`) |
| **Rotate Left** | `2` | `A` | Right Stick Left | `BTN2` (`L20`) |
| **Rotate Right** | `3` | `D` | Right Stick Right | `BTN3` (`L19`) |
| **Sprint (2x Forward)** | `4` | `Left Shift` | `R2` Trigger | - |
| **Toggle 1st / 3rd Person** | `5` | `V` | North Face Button (`Triangle` / `Y`) | - |
| **Strafe Left** | `6` | - | `L1` Shoulder (`BTN_WEST`) | `SW0` (`M20`, latching) |
| **Strafe Right** | `7` | - | `R1` Shoulder (`BTN_Z`) | `SW1` (`M19`, latching) |
| **Orbit Front / Back View** | `8` | `C` | East Face Button (`Circle` / `B`) | - |

> **Remapping keys:** Keyboard and gamepad bindings are defined in `KEYBOARD_BITS` and `PAD_BUTTON_BITS` at the top of [`pynq_controller.py`](pynq_controller.py) and can be customized without re-synthesizing the FPGA bitstream.

---

## Resource Utilization & Timing

Synthesized and implemented in **AMD/Xilinx Vivado 2025.2** targeting `xc7z020clg400-1` (full PS + PL raycaster build):

### Post-Implementation Utilization (`impl_1`)

| Resource | Used | Available | Utilization |
| :--- | ---: | ---: | ---: |
| **Slice LUTs** | 12,495 | 53,200 | **23.49%** |
| **Slice Registers (FFs)** | 1,963 | 106,400 | **1.84%** |
| **Block RAM Tiles (36 Kb)** | 16 | 140 | **11.43%** |
| **DSP48E1 Slices** | 50 | 220 | **22.73%** |

### Post-Route Timing Summary (`125 MHz` / `8.00 ns` Constraint)

| Metric | Value | Status |
| :--- | ---: | :--- |
| **Worst Negative Slack (WNS)** | `+2.522 ns` | Met (`TNS = 0.000 ns`, 0 failing endpoints) |
| **Worst Hold Slack (WHS)** | `+0.025 ns` | Met (`THS = 0.000 ns`, 0 failing endpoints) |
| **Total On-Chip Power** | `1.673 W` | 0 failed routes |

*(In diagnostic Color Bar mode with `TEST_PATTERN_MODE=1`, the standalone video transmitter uses ~153 LUTs and ~77 registers, or `< 1%` of the Zynq-7020).*

---

## Repository Structure

```text
hardware-raycaster-pynq/
|-- assets/floor/
|   `-- grass_source.png          # 512x512 seamless grass image used to build floor_grass.mem
|-- constraints/
|   `-- pynq-z2.xdc               # Pin & 125 MHz clock constraints for TUL PYNQ-Z2
|-- docs/                         # Porting notes, bring-up guides, and historical build reports
|-- rtl/
|   |-- include/
|   |   |-- dvi_pkg.svh           # 640x480 timing constants & pipeline delay (DEL_CYCLES = 6)
|   |   |-- fixp_pkg.svh          # Fixed-point types and rounding/casting macros
|   |   `-- tex_pkg.svh           # Wall texture dimensions & scaling constants
|   |-- dvi/                      # Sync generator, TMDS encoders, 10:1 OSERDESE2 & OBUFDS
|   |-- memfiles/                 # BRAM initialization data (.mem):
|   |   |-- map.mem               #   32x32 world grid (0 = open floor, 1..7 = wall texture ID)
|   |   |-- textures.mem          #   Seven 32x32 wall textures (4-bit texel indices)
|   |   |-- recode_lut.mem        #   15-color RGB888 lookup table per wall texture
|   |   |-- floor_grass.mem       #   128x128 RGB888 grass texture (16,384 entries)
|   |   |-- mm_tex8.mem           #   Seven 8x8 downsampled RGB888 tiles for the mini-map
|   |   |-- sprite_frames.mem     #   Six 99x185 4-bit palettized character animation frames
|   |   `-- sprite_pal.mem        #   16-entry RGB888 character sprite palette (0 = transparent)
|   |-- pynq_z2_top.sv            # Top-level: MMCM, reset, CDC/debounce, PS wrapper, raycaster & DVI
|   |-- raycast_top.sv            # Core integration: map mux, camera/orbit, sprite, mini-map & mux
|   |-- controls.sv               # Movement and rotation controller wrapper
|   |-- position.sv               # Per-axis collision & wall-sliding movement FSM (walk/sprint)
|   |-- rotation.sv               # Fixed-step view vector & 66-deg FOV camera plane rotation
|   |-- column_calc.sv            # Per-column ray setup, DDA invocation & wall height projection
|   |-- dda.sv                    # Digital Differential Analyzer grid stepping FSM
|   |-- newton_inv.sv             # 8-iteration (16-cycle) fixed-point Newton-Raphson reciprocal
|   |-- render.sv                 # Ping-pong column buffer & 6-stage wall texturing/shading pipeline
|   |-- view_heading.sv           # Frame-synchronized atan heading angle converter (0..1023)
|   |-- sky_renderer.sv           # Sky background and heading-tracked sun/halo renderer
|   |-- floor_renderer.sv         # Dual-path perspective grass floor texture renderer
|   `-- debug_overlay.sv          # Top-right hardware FPS counter & (X, Y) coordinate HUD
|-- tests/
|   `-- test_pynq_controller.py   # Unit tests with mocked evdev and pynq modules
|-- tools/
|   |-- make_floor.py             # Converts assets/floor/grass_source.png -> floor_grass.mem
|   `-- windows/check_link.ps1    # PowerShell Ethernet diagnostics for direct PC-to-PYNQ link
|-- user docs/                    # Architecture, clock-domain, memory-map & pipeline design docs
|-- vivado/
|   |-- build.tcl                 # Automated Zynq PS + AXI GPIO + PL synthesis/impl/XSA build
|   |-- build_colorbar.tcl        # Standalone HDMI color-bar test pattern build script
|   `-- open_gui.tcl              # Loads RTL + XDC into an in-memory Vivado GUI session
|-- pynq_controller.py            # PYNQ Linux controller: reads USB keyboard/gamepad -> AXI GPIO
`-- LICENSE                       # Apache License 2.0
```

---

## Getting Started

### Build & Deployment Workflow

```mermaid
flowchart LR
    BUILD["1. Vivado 2025.2 Build"] --> ARTIFACTS["2. Collect .bit and .hwh"]
    ARTIFACTS --> UPLOAD["3. Copy with pynq_controller.py"]
    UPLOAD --> CHECK["4. Verify USB Input"]
    CHECK --> PLAY["5. Load Overlay and Play"]
```

### 1. Prerequisites

- **Hardware:**
  - TUL PYNQ-Z2 board
  - microSD card (8 GB+) flashed with the **PYNQ-Z2 v3.1.1** image
  - HDMI monitor + HDMI cable (connected to **HDMI OUT / J11**)
  - USB keyboard (and optional USB gamepad) connected to the **USB Host** port (via a USB hub if using both)
  - Micro-USB data cable (`PROG/UART` port `J8`) and Ethernet cable (for direct PC link or LAN)
- **Host Software (to build from source):**
  - **AMD/Xilinx Vivado 2025.2** with TUL PYNQ-Z2 board files installed
  - Python 3 + `Pillow` *(optional, only needed if regenerating `floor_grass.mem` with `tools/make_floor.py`)*

### 2. Building the Bitstream & Hardware Handoff

No `.xpr` project files are tracked in Git; the entire Zynq PS block design (`processing_system7` + 9-bit `axi_gpio_0`), RTL compilation, synthesis, routing, reporting, and `.xsa` export are scripted in Tcl:

```bash
cd vivado
vivado -mode batch -source build.tcl
```

Once complete, collect the two matching build artifacts (they **must** come from the same build):

1. **Bitstream:** `vivado/project/hardware-raycaster-pynq.runs/impl_1/pynq_z2_top.bit` -> rename to **`hardware-raycaster-pynq.bit`**
2. **Hardware Handoff:** `vivado/project/hardware-raycaster-pynq.gen/sources_1/bd/ps_subsys/hw_handoff/ps_subsys.hwh` *(also archived inside `hardware-raycaster-pynq.xsa`)* -> rename to **`hardware-raycaster-pynq.hwh`**

*(Optional: to regenerate the grass floor BRAM file from a custom square image at `assets/floor/grass_source.png`, run `python3 tools/make_floor.py` before building).*

### 3. Board Setup & Running the Engine

1. **With board power OFF (`SW4` OFF):**
   - Set boot jumper **`JP1` to `SD`** (Linux does not boot in `JTAG` mode).
   - Set power jumper **`J9` to `USB`** (or `REG` when using a 7-15 V barrel adapter).
   - Insert the PYNQ microSD card, connect **HDMI OUT** to your monitor, connect your USB keyboard/gamepad to **USB Host**, connect Micro-USB to **PROG/UART**, and connect Ethernet to your PC (`192.168.2.1/24` -> board default `192.168.2.99`; on Windows you can verify connectivity with `tools\windows\check_link.ps1`).
2. **Boot & Upload Files:**
   - Switch power **ON** and allow ~1-2 minutes for PYNQ Linux to boot (`115200 8N1` over serial UART or Jupyter at `http://192.168.2.99`).
   - Ensure `python3-evdev` (`pip3 install evdev`) is installed on the board.
   - Place these three files into the **same directory** on the PYNQ filesystem:
     - `hardware-raycaster-pynq.bit`
     - `hardware-raycaster-pynq.hwh`
     - `pynq_controller.py`
3. **Verify Inputs (Optional Diagnostic Modes):**
   ```bash
   # Test USB keyboard W/A/S/D events without loading the FPGA overlay
   sudo python3 pynq_controller.py --check

   # Inspect USB gamepad button and axis evdev codes
   sudo python3 pynq_controller.py --pad-check
   ```
4. **Launch the Game:**
   ```bash
   sudo python3 pynq_controller.py
   ```
   The script validates the `.hwh` AXI GPIO base address, flashes `hardware-raycaster-pynq.bit` onto the PL via `pynq.Overlay`, and streams live keyboard/gamepad inputs at 60 Hz. Press `Ctrl+C` to exit cleanly (all GPIO bits are automatically cleared to `0`).
5. **Safe Shutdown:**
   Always shut Linux down cleanly before switching off board power to avoid microSD filesystem corruption:
   ```bash
   sudo shutdown -h now
   ```
   Wait ~20 seconds before flipping `SW4` OFF.

---

## Documentation

- **Bring-Up & Porting Guides (`docs/`):**
  - [PYNQ-Z2 Beginner JTAG Bring-Up Guide](docs/implementation_guide.md)
  - [PYNQ Linux & Ethernet Bring-Up Notes](docs/pynq_bringup.md)
  - [Porting Notes (Tang Primer 20K to PYNQ-Z2)](docs/porting_notes.md)
- **Hardware Design Reference (`user docs/`):**
  - [01 - Architecture Overview](user%20docs/01_architecture_overview.md)
  - [02 - Module Dependency Graph](user%20docs/02_module_dependency_graph.md)
  - [03 - Clock Domains](user%20docs/03_clock_domains.md)
  - [04 - Memory Map](user%20docs/04_memory_map.md)
  - [05 - Rendering Pipeline](user%20docs/05_rendering_pipeline.md)
  - [06 - Control FSM](user%20docs/06_control_fsm.md)
  - [07 - Video Pipeline](user%20docs/07_video_pipeline.md)
  - [08 - Fixed-Point Formats](user%20docs/08_fixed_point_formats.md)

---

## Team & Acknowledgements

Developed in the **Department of Electronics and Telecommunication Engineering**, **B.M.S. College of Engineering, Bengaluru**, under the guidance of **Dr. Balachandra K** (Professor & HOD, Dept. of ETE):

- **D S Srijith**
- **Hemanth V Nayaka**
- **Kaustubh**
- **Raunit Kapoor**

---

## License

This project is licensed under the **Apache License 2.0** - see the [LICENSE](LICENSE) file for details.
