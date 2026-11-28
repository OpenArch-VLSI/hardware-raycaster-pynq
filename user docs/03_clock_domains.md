# Clock Domains

## From the board clock to the HDMI output

| Signal | Frequency | Source and consumers |
| --- | --- | --- |
| `sysclk` | 125 MHz | Board input on H16. The XDC specifies an 8 ns period. It feeds `MMCME2_ADV.CLKIN1`. |
| `serial_clk` | 125 MHz | MMCM output 0 through `clk125_buf`. Drives `OSERDESE2.CLK` in all three serializer lanes. |
| `pixel_clk` | 25 MHz | MMCM output 1 through `clk25_buf`. Drives the game, the raster, the encoders and `OSERDESE2.CLKDIV`. It also feeds the differential clock output. |

The MMCM divides its input by 1 and multiplies by 8 for a 1 GHz internal clock. Its output divides are 8 for serial and 40 for pixels. At double data rate, five serial clock periods transmit ten bits per pixel per lane.

## Game and frame timing

Position, rotation, wall traversal, column storage, sky, floor and all overlays use the pixel clock. `dvi_sync` counts 800 pixel periods per line and 525 lines per frame. Dividing 25 MHz by both totals gives about 59.52 frames per second. The visible image is 640 × 480.

The frame signals are enables in this clock domain. `frame_start` marks visible pixel (0, 0) and `frame_done` marks (639, 479). The latter starts the control update and samples the view direction for the next published sky heading.

## Inputs crossing into the game

- **Buttons and switches.** Two flip-flops synchronize each input. When the 16-bit counter reaches its terminal count, the wrapper copies the second stage into the sampled inputs. The interval is 65,536 pixel clocks, about 2.62 ms.
- **PS control word.** GPIO channel 1 is written in the PS/AXI clock domain. The nine output bits pass through two pixel-clock registers on every tick. The wrapper ORs the six matching physical controls with their GPIO bits. Sprint, view toggle and front-view orbit come from GPIO alone.
- **Reset and lock.** The eight-bit power-on counter starts at 255 and decrements on locked pixel clocks until zero. Reset is asserted while the counter is nonzero or the MMCM is unlocked. LED0 reflects lock.
- **Pixel to serial.** `tmds_encoder` registers a ten-bit symbol per colour on the pixel clock. Each master/slave serializer takes both MMCM clocks to load a symbol and shift its bits.
