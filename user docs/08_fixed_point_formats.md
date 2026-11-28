# Fixed Point Formats

A stored integer with F fractional bits represents its raw value divided by 2^F. In the package types, the packed index 0 is the units bit and negative indices hold the fraction. The integer-bit count below includes the sign bit for signed types.

## Shared ray and texture types

| Package | Type | Signed | Integer bits | Fractional bits | Total bits | Use |
| --- | --- | --- | ---: | ---: | ---: | --- |
| `fixp_pkg` | `ray_fixp_t` | Yes | 2 | 10 | 12 | Direction, plane, trigonometric constants and movement components |
| `fixp_pkg` | `pos_fixp_t` | No | 5 | 8 | 13 | Player and selected camera coordinates, wall distance |
| `fixp_pkg` | `side_fixp_t` | No | 1 | 8 | 9 | Initial distance to a cell boundary along an axis |
| `fixp_pkg` | `ext_pos_fixp_t` | No | 8 | 8 | 16 | Extended side and delta distances in the grid traversal |
| `fixp_pkg` | `inv_dist_fixp_t` | No | 1 | 10 | 11 | Inverse wall distance in the height calculation |
| `fixp_pkg` | `inv_fixp_t` | No | 8 | 10 | 18 | Input, approximation and result in the reciprocal unit |
| `fixp_pkg` | `proj_fixp_t` | Yes | 6 | 10 | 16 | Wall-hit projection for the horizontal texture coordinate |
| `tex_pkg` | `tex_step_fixp_t` | No | 3 | 12 | 15 | Texture rows advanced per screen row |
| `tex_pkg` | `tex_zoom_fixp_t` | No | 4 | 4 | 8 | Texture offset for a wall clipped by the screen |
| `tex_pkg` | `align_fixp_t` | No | 6 | 12 | 18 | Scaled vertical texture alignment |

For example, 30.5 cells is 7,808 in the raw position format. One cell is 256 position units, so a camera pull of 384 units is 1.5 cells. Direction components have a scale of 1,024. The macros in `fixp_pkg` convert literals, align casts and provide rounded or truncating fixed-point multiplies.

## Floor projection

`floor_renderer` uses 16 fractional bits in its row and pixel calculations. `RD_TAB` contains 240 unsigned 32-bit entries, one per floor row. The row distance and camera arithmetic registers are signed 32-bit `int` values with 16 fractional bits. Position is shifted left by 8 and direction and plane by 6 to reach that scale.

Row-distance products use signed 64-bit `longint` arithmetic with 32 fractional bits before an arithmetic shift right by 16. The row-step calculation approximates division by 320 by multiplying by 3,277 and shifting right by 20. The world-coordinate sums `fx` and `fy` retain 16 fractional bits. Bits [15:9] of each form a 14-bit texture address, with Y above X.

## Sky projection

`sky_renderer` uses a 10-bit unsigned heading in units of 1/1024 turn. The 10-bit wrapped difference from the sun angle is interpreted as signed (−512 through 511) and extended to a signed 32-bit `int`. The column formula is `320 + ((sun_du * 216) >>> 6)`. Its multiplier represents 216/64 pixels per angle unit. Column, offsets and squared pixel distance are 32-bit integer quantities. The sky has no Q16 datapath.
