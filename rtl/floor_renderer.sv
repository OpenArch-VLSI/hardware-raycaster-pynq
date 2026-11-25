`include "fixp_pkg.svh"

`default_nettype none

// Grass floor on open-ground pixels (below the horizon, no wall in the column).
// Uses the same camera as the walls, so floor and walls line up.
//
// For a floor pixel at (col, row):
//   rowDist = 480 / (row - 240)                 same geometry as the wall heights
//   camX    = col / 320 - 1
//   floorX  = posX + rowDist * (dirX + planeX * camX)
//   floorY  = posY + rowDist * (dirY + planeY * camX)
//   texel   = fractional part of floorX and floorY, times 128
// Split into a per-row part and a per-column step:
//   floorX = Ax + Bx * col,   Ax = posX + rowDist * (dirX - planeX),   Bx = rowDist * planeX / 320
//
// Row values are calculated for the next row, then latched when the next row starts.
// Output appears 6 clocks after the pixel, like the renderer.
module floor_renderer
    import fixp_pkg::*;
(
    input  var logic        clk,
    input  var logic        in_range_i,
    input  var logic [9:0]  px_x_i,
    input  var logic [8:0]  px_y_i,
    input  var pos_fixp_t   pos_x_i,
    input  var pos_fixp_t   pos_y_i,
    input  var ray_fixp_t   dir_x_i,
    input  var ray_fixp_t   dir_y_i,
    input  var ray_fixp_t   plane_x_i,
    input  var ray_fixp_t   plane_y_i,
    output var logic [23:0] rgb_o           // {R, G, B}
);

// ----------------------------------------------------------------------------
// Parameters and tables
// ----------------------------------------------------------------------------

localparam int HORIZON  = 240;      // FRAME_HEIGHT / 2
localparam int TEX_BITS = 7;        // 128 x 128 texels
localparam int TEX_N    = 16384;

// RD_TAB[k] = 480 / k in Q16, for k = 0..239 (row = 240 + k).
// Row 240 (k = 0) uses 480, so the floor just below the horizon is far away.
function automatic logic [239:0][31:0] gen_rd_tab();
    logic [239:0][31:0] tab;
    real v;
    for (int k = 0; k < 240; k++) begin
        v = (k == 0) ? 480.0 : (480.0 / real'(k));
        tab[k] = 32'(int'(v * 65536.0 + 0.5));
    end
    return tab;
endfunction

localparam logic [239:0][31:0] RD_TAB = gen_rd_tab();

// Floor texture: index = {v[6:0], u[6:0]}, 24-bit RGB
logic [23:0] floor_tex [TEX_N];

`ifdef SIMULATION
    initial $readmemh("../memfiles/floor_grass.mem", floor_tex);
`else
    initial $readmemh("memfiles/floor_grass.mem", floor_tex);
`endif

// ----------------------------------------------------------------------------
// Row path: four clocks deep. The output at time T belongs to the row that was
// on px_y_i four clocks earlier, plus one (the row being prepared for).
// ----------------------------------------------------------------------------

int         k_i;
int         k_c;
logic [7:0] idx_r1;

assign k_i = int'(px_y_i) + 1 - HORIZON;
assign k_c = (k_i <= 0) ? 0 : ((k_i > 239) ? 239 : k_i);

// Stage registers (Q16 values)
int posx_r1, posy_r1, dmx_r1, dmy_r1, plx_r1, ply_r1;
int posx_r2, posy_r2, dmx_r2, dmy_r2, plx_r2, ply_r2;
int rd_r2;
int ax_r3, ay_r3, cx_r3, cy_r3;
int ax_r4, ay_r4, bx_r4, by_r4;

always_ff @(posedge clk) begin
    // R1: index and camera values in Q16
    idx_r1  <= 8'(k_c);
    posx_r1 <= int'(pos_x_i) <<< 8;
    posy_r1 <= int'(pos_y_i) <<< 8;
    dmx_r1  <= (int'($signed(dir_x_i)) - int'($signed(plane_x_i))) <<< 6;
    dmy_r1  <= (int'($signed(dir_y_i)) - int'($signed(plane_y_i))) <<< 6;
    plx_r1  <= int'($signed(plane_x_i)) <<< 6;
    ply_r1  <= int'($signed(plane_y_i)) <<< 6;

    // R2: row distance from the table, camera values carried along
    rd_r2   <= int'(RD_TAB[idx_r1]);
    posx_r2 <= posx_r1;
    posy_r2 <= posy_r1;
    dmx_r2  <= dmx_r1;
    dmy_r2  <= dmy_r1;
    plx_r2  <= plx_r1;
    ply_r2  <= ply_r1;

    // R3: products, Q32 to Q16 by >>> 16
    ax_r3 <= posx_r2 + int'(longint'(rd_r2) * longint'(dmx_r2) >>> 16);
    ay_r3 <= posy_r2 + int'(longint'(rd_r2) * longint'(dmy_r2) >>> 16);
    cx_r3 <=           int'(longint'(rd_r2) * longint'(plx_r2) >>> 16);
    cy_r3 <=           int'(longint'(rd_r2) * longint'(ply_r2) >>> 16);

    // R4: Bx = C / 320, using 3277 / 2^20 (error about 0.006 %)
    ax_r4 <= ax_r3;
    ay_r4 <= ay_r3;
    bx_r4 <= int'((longint'(cx_r3) * 3277) >>> 20);
    by_r4 <= int'((longint'(cy_r3) * 3277) >>> 20);
end

// ----------------------------------------------------------------------------
// Latch the row values at the start of each active row.
// B is latched when in_range rises. A is latched one clock later, so the last
// pixels of the previous row still use the old values.
// ----------------------------------------------------------------------------

logic in_range_q;
logic in_rise;
logic in_rise_d;
int   ax_lat;
int   ay_lat;
int   bx_lat;
int   by_lat;

assign in_rise = in_range_i && !in_range_q;

always_ff @(posedge clk) begin
    in_range_q <= in_range_i;
    in_rise_d  <= in_rise;
end

always_ff @(posedge clk) begin
    if (in_rise) begin
        bx_lat <= bx_r4;
        by_lat <= by_r4;
    end
    if (in_rise_d) begin
        ax_lat <= ax_r4;
        ay_lat <= ay_r4;
    end
end

// ----------------------------------------------------------------------------
// Pixel path
//   t   : px_x_i presented
//   t+1 : column registered
//   t+2 : B * column
//   t+3 : floorX, floorY
//   t+4 : texel address
//   t+5 : texture ROM read
//   t+6 : output
// ----------------------------------------------------------------------------

logic [9:0]  xq;
int          pxb;
int          pyb;
int          fx;
int          fy;
logic [13:0] tex_addr;
logic [23:0] tex_q;

always_ff @(posedge clk) begin
    xq       <= px_x_i;
    pxb      <= bx_lat * int'(xq);
    pyb      <= by_lat * int'(xq);
    fx       <= ax_lat + pxb;
    fy       <= ay_lat + pyb;
    tex_addr <= {fy[15 -: TEX_BITS], fx[15 -: TEX_BITS]};
    tex_q    <= floor_tex[tex_addr];
    rgb_o    <= tex_q;
end

endmodule

`resetall