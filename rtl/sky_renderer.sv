`default_nettype none

// Sky shown on open-ceiling pixels: one flat blue colour and a sun.
// The sun's column follows the view heading, so it turns with the camera.
// The output is registered: col and row must be presented one clock before the
// pixel is due (raycast_top delays them by five clocks).
module sky_renderer (
    input  var logic        clk,
    input  var logic [9:0]  col,        // screen column, 0..639
    input  var logic [8:0]  row,        // screen row, 0..239 (ceiling area)
    input  var logic [9:0]  heading,    // view heading, 1024 units per turn
    input  var logic [9:0]  frame_cnt,  // not used any more; kept so raycast_top is unchanged
    output var logic [23:0] rgb         // {R, G, B}
);

// ----------------------------------------------------------------------------
// Parameters
// ----------------------------------------------------------------------------

localparam int SUN_ANG  = 472;      // sun world angle: 40 units right of the start view
localparam int SUN_ROW  = 60;       // sun centre row
localparam int SUN_R    = 27;       // sun radius: 1.5x the original 18
localparam int HALO_W   = 9;        // halo width: 1.5x the original 6
localparam int SUN_R2   = SUN_R * SUN_R;
localparam int HALO_R2  = (SUN_R + HALO_W) * (SUN_R + HALO_W);

// Sky colour: one flat blue. Replace with the exact hex value when known.
localparam logic [23:0] SKY_COL  = 24'h3CB4E6;

// Sun: brighter than before (core near white, halo bright yellow)
localparam logic [23:0] SUN_COL  = 24'hFFFFFF;
localparam logic [23:0] HALO_COL = 24'hFFFBCC;

// ----------------------------------------------------------------------------
// Sun position: its screen column from its angle relative to the heading
// ----------------------------------------------------------------------------

logic [9:0] sun_d;
int         sun_du;
int         sun_col;

assign sun_d   = heading - 10'(SUN_ANG);
assign sun_du  = int'($signed(sun_d));              // -512..511
assign sun_col = 320 + ((sun_du * 216) >>> 6);      // 3.375 px per unit

// ----------------------------------------------------------------------------
// Distance from this pixel to the sun centre
// ----------------------------------------------------------------------------

int dxs;
int dys;
int d2;

assign dxs = int'(col) - sun_col;
assign dys = int'(row) - SUN_ROW;
assign d2  = dxs * dxs + dys * dys;

// ----------------------------------------------------------------------------
// Priority: sun > halo > flat sky
// ----------------------------------------------------------------------------

logic [23:0] next_rgb;

always_comb begin
    next_rgb = SKY_COL;
    if (d2 < HALO_R2)
        next_rgb = HALO_COL;
    if (d2 < SUN_R2)
        next_rgb = SUN_COL;
end

always_ff @(posedge clk)
    rgb <= next_rgb;

endmodule

`resetall