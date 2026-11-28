# Control State Machines

The last visible pixel, (639, 479), starts a movement update. The map lookup is available to `controls` until the next visible frame starts. All the state machines below run on the 25 MHz pixel clock.

## Position and collision

Three nested state machines in `position` update one coordinate at a time. The reset position is (30.5, 15.5).

| State machine | Order and purpose |
| --- | --- |
| `axis_state` | `ST_POS_X` then `ST_POS_Y`. Complete all four actions for each axis. |
| `cntrl_state` | `ST_FORWARD`, `ST_BACKWARD`, `ST_LEFT`, `ST_RIGHT`. Select the signed direction component for each action. |
| `calc_state` | `ST_IDLE` waits for frame end. `ST_CALC_DIR` selects the component. `ST_SCALE_DIR` scales it by speed. `ST_CALC_POS` forms the candidate coordinate. `ST_WAIT_LOOKUP` allows a map read. `ST_UPDATE_POS` commits an enabled step into an open cell. |

Opposing inputs on the same movement axis cancel. Checking X and Y separately allows movement along an open axis when the other is blocked. The board sets the nominal step to 0.05 cells per frame. Sprint doubles only the forward step to 0.10. The position calculation rounds to a grid with eight fractional bits. After the final Y/right check, the FSM returns to idle and registers `update_done_o` for rotation.

## Rotation

`controls` sets `ROT_DIV = 1`, so every completed position update starts `rotation`. The reset direction is (−1, 0) and the camera plane is (0, 0.66) before fixed-point quantization. Exactly one turn input enables a change. The board sets the nominal rotation step to 0.04 radians.

```text
ST_CALC_IDLE → ST_X_MULT_COS → ST_X_MULT_SIN → ST_X_SUB
             → ST_Y_MULT_SIN → ST_Y_MULT_COS → ST_Y_ADD
             → ST_X_MULT_COEFF → ST_Y_MULT_COEFF → ST_CALC_IDLE
```

The first six arithmetic states rotate the saved direction using sine and cosine. The coefficient states derive the perpendicular plane from the updated direction.

## Camera, walk cycle and strafe slide

- **View selection.** A rising V input toggles third person. A rising C input selects third person and toggles the orbit target between 0 (behind) and 512 (front) on a 1,024-unit circle. At frame end `psi` takes the shorter route by up to `ORB_STEP = 7` units, stopping at the target.
- **Camera placement.** Rotate the player direction by `psi`. Subtract that vector scaled by `CAM_PULL = 384` position units (1.5 cells) from the player position. Register the proposed position and cell, then read that cell. Use the proposed position only if it is in bounds and open. A blocked destination leaves the view origin at the player.
- **Walk cycle.** Forward or backward input advances a four-phase cycle of stand, left step, stand, right step. The phase changes every 15 frames, or 10 with sprint held. With neither input the cycle resets. The camera's front half and backward-only movement determine whether the front or rear set of three poses is drawn.
- **Slide.** An exclusive strafe input shifts the sprite one pixel per frame up to 24 pixels either side. Both or neither move it one pixel toward centre. The 99 × 185 sprite starts at x = 270 + offset and y = 295.

## Column calculation state machines

While `controls` advances the player once per frame, `render` runs its wall calculation once per column. The following transitions describe how `column_calc` coordinates its texture calculations, DDA traversal and reciprocal unit.

## `column_calc.sv` - Main FSM (`main_state`)
```mermaid
stateDiagram-v2
    ST_IDLE --> ST_CALC_RAY_X : start_i
    ST_CALC_RAY_X --> ST_CALC_RAY_DIR
    ST_CALC_RAY_DIR --> ST_CALC_DELTA_DIST_X : [Hardware: newton_inv (ray_dir_x)]
    ST_CALC_DELTA_DIST_X --> ST_CALC_DELTA_DIST_Y : inv_done
    ST_CALC_DELTA_DIST_Y --> ST_CALC_PERP_DIST : inv_done
    ST_CALC_PERP_DIST --> ST_CALC_SIDE_DIST
    ST_CALC_SIDE_DIST --> ST_RUN_DDA
    ST_RUN_DDA --> ST_CALC_WALL_DIST : dda_done [Hardware: dda]
    ST_CALC_WALL_DIST --> ST_INV_WALL_DIST : [Hardware: newton_inv (wall_dist)]
    ST_INV_WALL_DIST --> ST_CALC_LINE_HEIGHT : inv_done
    ST_CALC_LINE_HEIGHT --> ST_IDLE
```

## `column_calc.sv` - Texture FSM (`tex_state`)
```mermaid
stateDiagram-v2
    ST_TEX_IDLE --> ST_TEX_STEP : (main_state == ST_CALC_WALL_DIST)
    ST_TEX_STEP --> ST_TEX_DIST
    ST_TEX_DIST --> ST_TEX_X
    ST_TEX_X --> ST_TEX_MIRROR
    ST_TEX_MIRROR --> ST_TEX_IDLE
```

## `dda.sv` - DDA FSM (`state`)
```mermaid
stateDiagram-v2
    ST_IDLE --> ST_CALC_DDA : start_i
    ST_CALC_DDA --> ST_IDLE : valid_hit (wall_hit_i && !wait_rom_read)
    ST_CALC_DDA --> ST_CALC_DDA : !valid_hit [Wait for ROM delay and check map_x/y step]
```

## `newton_inv.sv` - Newton's Method FSM (`state`)
```mermaid
stateDiagram-v2
    ST_IDLE --> ST_CALC_SHIFT : start_i
    ST_CALC_SHIFT --> ST_SHIFT_INPUT
    ST_SHIFT_INPUT --> ST_ITERATE
    ST_ITERATE --> ST_SHIFT_OUTPUT : cnt_done (iter_cnt == N_ITER_CYCLES - 1)
    ST_SHIFT_OUTPUT --> ST_RES_OUT
    ST_RES_OUT --> ST_CALC_SHIFT : start_i
    ST_RES_OUT --> ST_IDLE : !start_i
```
