# Memory Map

The game reads seven hexadecimal text files from `rtl/memfiles`. Entries are whitespace-separated. The bytes column gives the tracked file size with LF line endings. A CRLF checkout adds one byte per line. Entry width is the width of the RTL array element.

The RTL uses the `memfiles` prefix for the build and `../memfiles` when the `SIMULATION` macro is defined.

| File | Layout | Entries | Bits per entry | Text bytes (LF) | Meaning |
| --- | --- | ---: | ---: | ---: | --- |
| `map.mem` | 32 rows × 32 cells | 1,024 | 3 | 2,048 | One hex digit per cell. Zero is open. Values 1–7 select walls. Address = 32 × y + x. |
| `textures.mem` | 7 tiles × 32 × 32 | 7,168 | 4 | 14,336 | One hex digit per texel, 0–E. Indexed by tile, row, column. |
| `recode_lut.mem` | 7 palettes × 15 slots | 105 | 24 | 557 | RGB888 hex for each wall palette slot. Some values omit leading zeroes. |
| `mm_tex8.mem` | 7 tiles × 8 × 8 | 448 | 24 | 3,136 | Six hex digits (RRGGBB) per mini-map wall texel. |
| `floor_grass.mem` | 128 rows × 128 columns | 16,384 | 24 | 114,688 | One RRGGBB texel per line. Generated from `assets/floor/grass_source.png` by `tools/make_floor.py`. |
| `sprite_frames.mem` | 6 frames × 185 rows × 99 columns | 109,890 | 4 | 219,780 | One palette index per texel. Frames 0–2 face away and 3–5 face forward. Each group holds standing, left-step and right-step poses. |
| `sprite_pal.mem` | 16 slots | 16 | 24 | 112 | RRGGBB per slot. The sprite selector treats index 0 as transparent. Indices 1–15 are visible. |

`map.mem` contains 319 wall cells and 705 open cells. The wall renderer subtracts one from a wall ID to address texture banks 0–6. Within a wall palette, code 0 is a colour. Transparency applies to the sprite.

## Internal storage

`render.frame_buffer` holds two banks of 640 wall-column records. Each 32-bit record packs a 3-bit texture number, 1 shade bit, 5-bit texture X, 15-bit texture step and 8 upper wall-height bits. The renderer writes one bank as it reads the other. The map also serves movement collision, the camera destination check and the mini-map. The floor distance, orbit trigonometry and heading tables are defined in RTL.

## Processor-visible GPIO

The saved `ps_subsys` block design assigns `axi_gpio_0` a 64 KiB segment starting at `0x41200000`.
The local handoff gives `C_BASEADDR=0x41200000`, `C_HIGHADDR=0x4120FFFF` and `C_GPIO_WIDTH=9`.
The controller writes channel 1 with mask `0x1FF`.
Bits 0–8 carry forward, backward, rotate left, rotate right, sprint, third-person toggle, strafe left, strafe right and front-view orbit, respectively. The ROM addresses above are internal to the renderer.
