# Architecture Overview

The PYNQ-Z2 uses one ray per screen column to draw walls in a 32 × 32 grid. The game runs in programmable logic. The processing system reads USB input and supplies nine control bits to the board wrapper.

## Top-level block diagram

```mermaid
flowchart TD
    USB["Keyboard and gamepad"] --> PY["pynq_controller.py"]
    PY --> GPIO["PS and AXI GPIO"]
    GPIO --> SYNC["GPIO synchronizer"]
    BOARD["BTN0–BTN3 and SW0–SW1"] --> SAMPLE["Synchronizers and periodic sampling"]
    SYNC --> KEYS["Combined controls"]
    SAMPLE --> KEYS
    KEYS --> CONTROL["controls: position and rotation"]
    KEYS --> CAM["View mode, orbit and sprite"]
    CONTROL --> CAM
    CAM --> WALL["render: per-column wall data and per-pixel colour"]
    MAP[("Map ROM")] --> WALL
    MAP --> CONTROL
    MAP --> CAM
    CAM --> FLOOR["floor_renderer"]
    CAM --> HEAD["view_heading"]
    HEAD --> SKY["sky_renderer"]
    CONTROL --> HUD["Mini-map and debug_overlay"]
    WALL --> MIX["Pixel selection in raycast_top"]
    FLOOR --> MIX
    SKY --> MIX
    CAM --> MIX
    HUD --> MIX
    MIX --> MUX["Board RGB mux"]
    BARS["Test bars"] --> MUX
    MUX --> DVI["dvi_top"]
    DVI -->|"Coordinates and visible range"| WALL
    DVI --> TX["TMDS data and clock pairs"]
```

## From input to view

The PS wrapper exports GPIO channel 1 as `ps_keys_o[8:0]`.
`pynq_z2_top` synchronizes that word to the pixel clock and ORs corresponding bits with the sampled buttons and switches.

In `raycast_top`, `controls` starts a position update at the last visible pixel, checks the destination cells, then updates direction and camera plane. The player starts at (30.5, 15.5), facing (−1, 0), with a plane coefficient of 0.66.

In first person the renderer uses the player's position and orientation. In third person, the orbit logic rotates the view and proposes a point 1.5 cells behind the player along that direction. A single in-bounds, empty destination cell qualifies the camera position. Otherwise the renderer uses the player's position with the orbit orientation.

## From view to display

| Block | Work performed |
| --- | --- |
| `render`, `column_calc`, `dda`, `newton_inv` | Trace each column to its wall, buffer the hit properties, then look up and shade wall texels. |
| `floor_renderer` | Project open ground into world coordinates and sample a repeating 128 × 128 grass tile. |
| `view_heading` and `sky_renderer` | Convert the view direction to a heading once per frame and use it to place the sun and halo in the blue sky. |
| Sprite and mini-map logic in `raycast_top` | Draw the third-person player from an indexed sprite and place a rotating, player-centred map in the top left. |
| `debug_overlay` | Draw the FPS count and integer player coordinates in the top right. |
| `pynq_z2_top` and `dvi_top` | Select game RGB or test bars, align sync with the game pixel pipeline, encode the three colour lanes and drive the differential outputs. |

The wall, floor, sky and overlay paths converge six pixel clocks after the input coordinate. The board's MMCM supplies the 25 MHz pixel clock and the 125 MHz serializer clock.
