# Porting Notes — Tang Primer 20K to PYNQ-Z2

## Clock generation and reset

The PYNQ-Z2 port uses the 7-series `MMCME2_ADV` clock manager in place of the original PLL. The board target is `xc7z020clg400-1`. With a 125 MHz input, input divide of 1 and feedback multiplier of 8, the internal clock is 1 GHz. Output divides of 8 and 40 supply the 125 MHz serial and 25 MHz pixel clocks. Separate `BUFG` instances buffer these outputs and the feedback path.

The board wrapper derives reset from the lock signal and an eight-bit power-on counter. The counter starts at 255 and counts down on locked pixel clocks. LED0 exposes lock directly. The four buttons remain available for movement.

## Serializer and differential outputs

Each colour lane uses a master and slave `OSERDESE2` in 10-bit DDR mode. The pixel clock loads a symbol and five serial clock periods carry its ten bits. Bit 0 maps to master D1, bits 1 through 7 to master D2 through D8, and bits 8 and 9 to slave D3 and D4.

The port replaces the Gowin `TLVDS_OBUF` with `OBUFDS` configured for `TMDS_33`. Three differential pairs carry data and a fourth forwards the pixel clock. The hot-plug pin on R19 is an input. The transmitter runs from its timing counters independently of that pin.

## Inputs and processing system

The processing system writes nine active-high control bits through an output-only AXI GPIO. The board wrapper uses two pixel-clock registers for the GPIO bits and two for each physical input. A 16-bit counter samples the synchronized buttons and switches every 65,536 pixel clocks. Corresponding movement bits are ORed together.

BTN0 and BTN1 move forward and backward. BTN2 and BTN3 turn. SW0 and SW1 strafe. The software word also carries forward sprint, a third-person toggle and a front-view orbit toggle. Position, rotation and rendering all run on the pixel clock.

## Video modes

The same board wrapper and PS block design serve both modes. The default selects the raycaster RGB output. Setting `TEST_PATTERN_MODE=1` selects red, green and blue bars before the DVI transmitter. The game uses a six-clock pixel path with parallel sky, floor, sprite, mini-map and debug paths. Both modes use the 640 × 480 raster with 800 × 525 total timing.
