# Rendering Pipeline

A wall ray supplies one column's worth of data. Six pixel-clock stages turn that data into individual wall pixels. Floor, sky and overlays follow parallel paths so their results meet at the same screen coordinate.

## Column calculation

1. At frame start, `render` swaps column banks and starts `column_calc`. The calculator captures a column number and the selected camera position, direction and plane. It forms a ray by adding a scaled camera-plane vector to the view direction.
2. `newton_inv` computes reciprocal direction magnitudes for the X and Y grid spacings. `column_calc` combines these with the distances to the first grid boundaries.
3. `dda` steps to the nearer grid boundary, allowing a clock for the map read. A nonzero cell ends traversal and identifies the wall. The hit side determines shading.
4. `column_calc` subtracts the last grid step from the accumulated distance. Its reciprocal sets the projected height. A companion state machine obtains the vertical texture step and horizontal texel coordinate and mirrors the coordinate for the appropriate wall face.
5. Each completed ray writes one record into one of two 640-column banks. The pixel path reads the opposite bank. The next column starts after the current one finishes.

## Six-stage wall path

| RTL stage | Result after the input coordinate | Operation |
| --- | --- | --- |
| 0 | 1 clock | Read the active column record and register the screen row. |
| 1 | 2 clocks | Centre the wall slice around row 240, test its bounds and calculate vertical alignment and zoom. |
| 2 | 3 clocks | Scale the alignment by the texture step and clamp the wall texture row to 31. |
| 3 | 4 clocks | Read the four-bit colour code from the selected 32 × 32 wall texture. |
| 4 | 5 clocks | Use the texture number and code to read the 24-bit wall palette. |
| 5 | 6 clocks | Shade a Y-side hit by halving the colour channels. Register RGB and masks for open sky and open floor. |

## Floor and sky

**Floor.** For active rows 241–479 the distance table represents `480 / (row − 240)`. The horizon entry for row 240 uses 480. A four-clock row path prepares the next row's world-space origin A and per-column increment B from the same camera used for walls. At row start the renderer latches B, then A one clock later.

| Floor pixel clock | Operation |
| --- | --- |
| 1 | Register the screen column. |
| 2 | Multiply B by the column for both axes. |
| 3 | Add A to obtain world X and Y. |
| 4 | Use the high seven fractional bits of each coordinate to address the repeating 128 × 128 tile. |
| 5 | Read one RRGGBB texel from `floor_grass.mem`. |
| 6 | Register floor RGB for selection by the open-ground mask. |

**Sky.** `view_heading` samples the view direction at frame end and publishes the heading at frame start, in units of 1/1024 turn. The sun is fixed at world angle 472 and screen row 60. The signed, wrapped heading difference sets its screen column. Five clocks of coordinate delay and one registered colour decision align the sky with the wall mask.

| Sky parameter | Effect |
| --- | --- |
| `SKY_COL = 3CB4E6` | Background RGB |
| `SUN_R = 27` | White (`FFFFFF`) core, radius in pixels |
| `HALO_W = 9` | Pale yellow (`FFFBCC`) halo beyond the core |

## Overlays and final priority

- **Player sprite.** In third person, a 99 × 185 box starts at (270 + slide offset, 295). Clock 1 reads the pixel's palette index from the selected pose in `sprite_frames.mem`. Clock 2 reads its palette colour and tests for transparency. Four more registers align the result.
- **Debug panel.** `debug_overlay` counts frame-end pulses over 25,000,000 pixel clocks. It latches FPS and integer player cell digits for display at frame end. Clock 1 locates the character and shadow, clock 2 reads the glyph bits and clock 3 chooses text, shadow or panel colour. Three more registers align the panel. The 116 × 40 panel begins at (516, 8), with gold (`FFAA00`) labels, white values and a two-pixel shadow.
- **Mini-map.** A 128-pixel disc centred at (72, 72) shows eight pixels per cell. At clock 1 the logic registers offsets and flags. At clock 2 it rotates the offsets by the player's facing and adds the player position. Clock 3 captures the clamped cell address and local texel coordinates. Clock 4 reads the map. Clock 5 reads the 8 × 8 wall tile from `mm_tex8.mem` and registers the floor, arrow or ring selection. Clock 6 aligns these results.
- **Composition.** A visible mini-map pixel has first priority, then the debug panel, then an opaque sprite pixel. Elsewhere the wall RGB or its sky/floor replacement reaches the video transmitter.
