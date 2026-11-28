# Video Pipeline

`dvi_top` connects the raster generator, sync delay, three TMDS encoders, three serializers and four differential output buffers. The board wrapper supplies the clocks and selects the RGB source.

## 1. Generate pixel coordinates

`dvi_sync` advances horizontal and vertical counters on the 25 MHz pixel clock. It registers `pixel_x_o`, `pixel_y_o`, `visible_range_o`, `hsync_o` and `vsync_o`. Sync pulses are active low. During blanking, each coordinate beyond its own visible limit is driven to zero. Use the visible-range bit to identify active pixels.

| Axis | Active | Front porch | Sync | Back porch | Total |
| --- | ---: | ---: | ---: | ---: | ---: |
| Horizontal (pixel clocks) | 640 | 16 | 96 | 48 | 800 |
| Vertical (lines) | 480 | 10 | 2 | 33 | 525 |

At 25 MHz this timing gives about 59.52 frames per second. `dvi_top` exposes the coordinates and visible range to `pynq_z2_top`, which passes them to `raycast_top` and uses X for the diagnostic bars.

## 2. Align RGB and control

The game produces RGB six pixel clocks after the coordinate. A single `delay` instance with `WIDTH=3` and `N_CYCLES=DEL_CYCLES` carries vertical sync, horizontal sync and visible range together. With `DEL_CYCLES=6` it uses a six-entry ring. The diagnostic RGB mux selects colours directly from X, while the transmitter uses the same sync delay in both modes.

## 3. Encode each colour

Each `tmds_encoder` registers a ten-bit TMDS symbol for one eight-bit colour sample. For active pixels it chooses XOR or XNOR coding and tracks disparity to balance the transmitted bits. During blanking it emits a control symbol and clears the disparity count. Blue carries horizontal sync on C0 and vertical sync on C1. Red and green have both control inputs tied low.

## 4. Serialize and drive the pins

Each `serializer` maps its word onto a master/slave `OSERDESE2` pair. `CLKDIV` is the 25 MHz pixel clock and `CLK` is the 125 MHz serial clock. Double data rate gives ten bits in five serial clock periods, or 250 Mb/s per colour lane. Bit 0 connects to master D1.

Each `ds_buf` wraps an `OBUFDS` set to `TMDS_33`. Blue uses data pair 0, green pair 1, red pair 2. The fourth buffer forwards the pixel clock to the clock pair. The board wrapper exposes the hot-plug input and does not use it to gate the transmitter.
