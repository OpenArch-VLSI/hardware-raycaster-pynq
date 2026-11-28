# Module Dependency Graph

The top-level module is `pynq_z2_top` in both Vivado builds. A module name on the left identifies the instantiated type. Names in parentheses identify the instances in the RTL.

```text
pynq_z2_top
├── MMCME2_ADV (mmcme2_inst)
├── BUFG (clkf_buf, clk125_buf, clk25_buf)
├── ps_subsys_wrapper (ps_subsys_inst)
│   └── ps_subsys (ps_subsys_i, generated block design)
├── raycast_top (raycast_inst)
│   ├── render (render)
│   │   └── column_calc (column_calc)
│   │       ├── newton_inv (newton_inv)
│   │       └── dda (dda)
│   ├── controls (controls)
│   │   ├── position (position)
│   │   └── rotation (rotation)
│   ├── view_heading (view_heading_inst)
│   ├── sky_renderer (sky_inst)
│   ├── floor_renderer (floor_inst)
│   └── debug_overlay (dbg_inst)
└── dvi_top (dvi_top_inst)
    ├── dvi_sync (i_dvi_sync)
    ├── delay (delay)
    ├── tmds_encoder (blue_encoder, green_encoder, red_encoder)
    ├── serializer (blue_serializer, green_serializer, red_serializer)
    │   └── OSERDESE2 (SerializerMaster, SerializerSlave in each lane)
    └── ds_buf (blue_ds_buf, green_ds_buf, red_ds_buf, clk_ds_buf)
        └── OBUFDS (tmds_buf in each buffer)
```

The top-level RGB mux selects `raycast_inst` or the locally generated bars using `TEST_PATTERN_MODE`. Both `raycast_inst` and `dvi_top_inst` are unconditional instances. The camera orbit, sprite ROM and mini-map logic live directly in `raycast_top`.

## Generated and shared dependencies

Vivado creates `ps_subsys_wrapper` from the block design. In the saved design, `processing_system7_0` drives `axi_gpio_0` through `ps7_0_axi_periph`, and `rst_ps7_0_100M` supplies the peripheral reset. The wrapper presents a nine-bit output to the board RTL.

The packages `dvi_pkg`, `fixp_pkg` and `tex_pkg` supply raster constants, fixed-point types and texture geometry. ROM initialization files supply data for `raycast_top`, `render` and `floor_renderer`. These files are build dependencies outside the instance tree.
