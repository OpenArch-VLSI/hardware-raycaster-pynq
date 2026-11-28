# Hardware Raycaster Documentation

The PYNQ-Z2 draws a 640 × 480 view of a 32 × 32 maze. The FPGA computes wall intersections, colours the pixels and sends video to HDMI TX. The processing system lets a keyboard and gamepad share the controls with the board buttons and switches.

## Documentation index

| Guide | What it explains |
| --- | --- |
| [01 Architecture Overview](01_architecture_overview.md) | How a control input or screen coordinate travels through the system |
| [02 Module Dependency Graph](02_module_dependency_graph.md) | Which modules the board wrapper and raycaster instantiate |
| [03 Clock Domains](03_clock_domains.md) | Where the clocks come from and how inputs reach the game |
| [04 Memory Map](04_memory_map.md) | ROM contents, the wall-column buffer and the GPIO address |
| [05 Rendering Pipeline](05_rendering_pipeline.md) | How a column becomes a textured wall and how the pixel layers combine |
| [06 Control State Machines](06_control_fsm.md) | Movement, collision, rotation, camera orbit and sprite animation |
| [07 Video Pipeline](07_video_pipeline.md) | Raster timing, TMDS encoding, serialization and differential outputs |
| [08 Fixed Point Formats](08_fixed_point_formats.md) | How to interpret the position, vector, texture and floor arithmetic |

## Current features

- Seven textured wall types, a perspective grass floor and a blue sky with a sun that follows the camera heading.
- First-person and third-person views. V toggles the third-person sprite. C selects third person and swings the camera between rear and front views.
- Forward and backward movement, turning, lateral movement, wall collision and forward sprint. W/S walk, A/D turn and Left Shift sprints. The gamepad or board switches supply lateral movement.
- A six-frame player sprite with standing and walking poses, a rotating 128-pixel mini-map, and a panel showing FPS and player cell coordinates.
- A 25 MHz game and pixel clock, a 125 MHz DDR serial clock and a nominal 59.5 Hz frame rate. A separate build selects the three-colour diagnostic pattern.

For build and board instructions, see the [implementation guide](../docs/implementation_guide.md) and [PYNQ bring-up notes](../docs/pynq_bringup.md).
