// Debug overlay: frames per second and player cell position, top-right corner.
// Minecraft-style panel: dark stone fill, bevelled edge, black outline, gold labels,
// white values, and a one-font-pixel drop shadow on the text.
// FPS is counted over one second (25 MHz pixel clock). Text is a 5x7 font drawn at 2x
// (10 x 14 pixels per character, 12 pixels per character cell).
// Pipeline: six clocks from the pixel coordinate to the output, matching the renderer
// (DEL_CYCLES = 6), so the overlay lines up with the 3D view.
module debug_overlay (
    input  var logic        px_clk,
    input  var logic        rst,
    input  var logic [9:0]  px_x_i,
    input  var logic [9:0]  px_y_i,
    input  var logic        in_range_i,
    input  var logic        frame_done_i,
    input  var logic [12:0] pos_x_i,      // raw player position, 5.8 fixed point
    input  var logic [12:0] pos_y_i,
    output var logic        dbg_sel_o,    // true where the overlay draws
    output var logic [7:0]  dbg_r_o,
    output var logic [7:0]  dbg_g_o,
    output var logic [7:0]  dbg_b_o
);

// ----------------------------------------------------------------------------
// Geometry (same box position as before)
// ----------------------------------------------------------------------------

localparam int BOX_X0  = 516;       // box position: right and top margin of 8 pixels
localparam int BOX_Y0  = 8;
localparam int BOX_W   = 116;
localparam int BOX_H   = 40;
localparam int TXT_X   = 4;         // text start inside the box
localparam int LINE_Y0 = 4;         // first line top inside the box
localparam int LINE_H  = 16;        // line pitch
localparam int CHAR_W  = 12;        // character pitch
localparam int SHADOW  = 2;         // shadow offset in pixels (one font pixel)
localparam int WINDOW  = 25000000;  // one second at 25 MHz

// ----------------------------------------------------------------------------
// Palette
// ----------------------------------------------------------------------------

localparam logic [23:0] COL_OUTLINE = 24'h000000;
localparam logic [23:0] COL_LIGHT   = 24'h6E6E6E;   // top and left highlight
localparam logic [23:0] COL_DARK    = 24'h1E1E1E;   // bottom and right shade
localparam logic [23:0] COL_FILL    = 24'h3A3A3A;   // stone fill
localparam logic [23:0] COL_SHADOW  = 24'h121212;   // text drop shadow
localparam logic [23:0] COL_WHITE   = 24'hFFFFFF;   // values
localparam logic [23:0] COL_GOLD    = 24'hFFAA00;   // labels

// Bevel codes for pixels inside the box
localparam logic [2:0] BV_FILL    = 3'd0;
localparam logic [2:0] BV_OUTLINE = 3'd1;
localparam logic [2:0] BV_LIGHT   = 3'd2;
localparam logic [2:0] BV_DARK    = 3'd3;

// ----------------------------------------------------------------------------
// Font
// ----------------------------------------------------------------------------

localparam logic [3:0] CH_F  = 4'd10;
localparam logic [3:0] CH_P  = 4'd11;
localparam logic [3:0] CH_S  = 4'd12;
localparam logic [3:0] CH_X  = 4'd13;
localparam logic [3:0] CH_Y  = 4'd14;
localparam logic [3:0] CH_SP = 4'd15;

// font: index = glyph * 7 + row, bit 4 is the left-most column
localparam logic [4:0] FONT [112] = '{
    5'b01110, 5'b10001, 5'b10011, 5'b10101, 5'b11001, 5'b10001, 5'b01110,
    5'b00100, 5'b01100, 5'b00100, 5'b00100, 5'b00100, 5'b00100, 5'b01110,
    5'b01110, 5'b10001, 5'b00001, 5'b00010, 5'b00100, 5'b01000, 5'b11111,
    5'b11111, 5'b00010, 5'b00100, 5'b00010, 5'b00001, 5'b10001, 5'b01110,
    5'b00010, 5'b00110, 5'b01010, 5'b10010, 5'b11111, 5'b00010, 5'b00010,
    5'b11111, 5'b10000, 5'b11110, 5'b00001, 5'b00001, 5'b10001, 5'b01110,
    5'b00110, 5'b01000, 5'b10000, 5'b11110, 5'b10001, 5'b10001, 5'b01110,
    5'b11111, 5'b00001, 5'b00010, 5'b00100, 5'b01000, 5'b01000, 5'b01000,
    5'b01110, 5'b10001, 5'b10001, 5'b01110, 5'b10001, 5'b10001, 5'b01110,
    5'b01110, 5'b10001, 5'b10001, 5'b01111, 5'b00001, 5'b00010, 5'b01100,
    5'b11111, 5'b10000, 5'b10000, 5'b11110, 5'b10000, 5'b10000, 5'b10000,
    5'b11110, 5'b10001, 5'b10001, 5'b11110, 5'b10000, 5'b10000, 5'b10000,
    5'b01111, 5'b10000, 5'b10000, 5'b01110, 5'b00001, 5'b00001, 5'b11110,
    5'b10001, 5'b10001, 5'b01010, 5'b00100, 5'b01010, 5'b10001, 5'b10001,
    5'b10001, 5'b10001, 5'b01010, 5'b00100, 5'b00100, 5'b00100, 5'b00100,
    5'b00000, 5'b00000, 5'b00000, 5'b00000, 5'b00000, 5'b00000, 5'b00000
};

// ----------------------------------------------------------------------------
// Frame rate: frames counted over one second
// ----------------------------------------------------------------------------

logic [24:0] win_cnt;
logic [9:0]  frames_cnt;
logic [9:0]  fps;

always_ff @(posedge px_clk)
    if (rst) begin
        win_cnt    <= '0;
        frames_cnt <= '0;
        fps        <= '0;
    end else begin
        if (frame_done_i)
            frames_cnt <= frames_cnt + 10'd1;
        if (win_cnt == WINDOW - 1) begin
            win_cnt    <= '0;
            fps        <= frames_cnt;
            frames_cnt <= '0;
        end else
            win_cnt <= win_cnt + 25'd1;
    end

// ----------------------------------------------------------------------------
// Text: updated once per frame, so it never changes while a frame is drawn
// ----------------------------------------------------------------------------

logic [3:0] txt0 [7];   // F P S space h t o
logic [3:0] txt1 [9];   // X space xt xo space Y space yt yo

always_ff @(posedge px_clk)
    if (frame_done_i) begin
        txt0[0] <= CH_F;
        txt0[1] <= CH_P;
        txt0[2] <= CH_S;
        txt0[3] <= CH_SP;
        txt0[4] <= 4'((fps / 10'd100) % 10'd10);
        txt0[5] <= 4'((fps / 10'd10) % 10'd10);
        txt0[6] <= 4'(fps % 10'd10);
        txt1[0] <= CH_X;
        txt1[1] <= CH_SP;
        txt1[2] <= 4'(pos_x_i[12:8] / 5'd10);
        txt1[3] <= 4'(pos_x_i[12:8] % 5'd10);
        txt1[4] <= CH_SP;
        txt1[5] <= CH_Y;
        txt1[6] <= CH_SP;
        txt1[7] <= 4'(pos_y_i[12:8] / 5'd10);
        txt1[8] <= 4'(pos_y_i[12:8] % 5'd10);
    end

// ----------------------------------------------------------------------------
// Pixel geometry: the text itself, and the same text offset for the shadow
// ----------------------------------------------------------------------------

int lx;
int ly;
int tx;
int lrow;
int line_n;
int char_idx;
int col;

int sx;
int sy;
int stx;
int slrow;
int sline_n;
int schar_idx;
int scol;

logic       in_box;
logic       in_text_m;
logic       in_text_s;
logic       label_now;
logic [2:0] bevel_now;
logic [3:0] ch_m;
logic [3:0] ch_s;

assign lx       = int'(px_x_i) - BOX_X0;
assign ly       = int'(px_y_i) - BOX_Y0;
assign in_box   = in_range_i && (lx >= 0) && (lx < BOX_W) && (ly >= 0) && (ly < BOX_H);
assign tx       = lx - TXT_X;
assign lrow     = (ly - LINE_Y0) % LINE_H;
assign line_n   = (ly - LINE_Y0) / LINE_H;
assign char_idx = tx / CHAR_W;
assign col      = tx % CHAR_W;
assign in_text_m = in_box && (tx >= 0) && (ly >= LINE_Y0) && (ly < LINE_Y0 + 2 * LINE_H) && (lrow < 14);

// Shadow: the same text, moved up and left by SHADOW pixels
assign sx        = lx - SHADOW;
assign sy        = ly - SHADOW;
assign stx       = sx - TXT_X;
assign slrow     = (sy - LINE_Y0) % LINE_H;
assign sline_n   = (sy - LINE_Y0) / LINE_H;
assign schar_idx = stx / CHAR_W;
assign scol      = stx % CHAR_W;
assign in_text_s = in_range_i && (stx >= 0) && (sy >= LINE_Y0) && (sy < LINE_Y0 + 2 * LINE_H) && (slrow < 14);

// Character under each pixel
always_comb begin
    ch_m = CH_SP;
    if (line_n == 0 && char_idx >= 0 && char_idx < 7)
        ch_m = txt0[char_idx];
    else if (line_n == 1 && char_idx >= 0 && char_idx < 9)
        ch_m = txt1[char_idx];
end

always_comb begin
    ch_s = CH_SP;
    if (sline_n == 0 && schar_idx >= 0 && schar_idx < 7)
        ch_s = txt0[schar_idx];
    else if (sline_n == 1 && schar_idx >= 0 && schar_idx < 9)
        ch_s = txt1[schar_idx];
end

// Labels (FPS, X, Y) are gold; values are white
assign label_now = (line_n == 0 && char_idx >= 0 && char_idx <= 2) ||
                   (line_n == 1 && (char_idx == 0 || char_idx == 5));

// Bevelled edge of the box
always_comb begin
    if (lx == 0 || lx == BOX_W - 1 || ly == 0 || ly == BOX_H - 1)
        bevel_now = BV_OUTLINE;
    else if (lx == 1 || ly == 1)
        bevel_now = BV_LIGHT;
    else if (lx == BOX_W - 2 || ly == BOX_H - 2)
        bevel_now = BV_DARK;
    else
        bevel_now = BV_FILL;
end

// ----------------------------------------------------------------------------
// Stage 1 (t+1): character, glyph cell and flags for text and shadow
// ----------------------------------------------------------------------------

logic       s1_in;
logic       s1_box;
logic       s1_lab;
logic [2:0] s1_bev;
logic       s1_cm;
logic [2:0] s1_gxm;
logic [2:0] s1_gym;
logic [3:0] s1_chm;
logic       s1_cs;
logic [2:0] s1_gxs;
logic [2:0] s1_gys;
logic [3:0] s1_chs;

always_ff @(posedge px_clk) begin
    s1_in  <= in_range_i;
    s1_box <= in_box;
    s1_lab <= label_now;
    s1_bev <= bevel_now;
    s1_cm  <= in_text_m && (col < 10);
    s1_gxm <= 3'(col / 2);
    s1_gym <= 3'(lrow / 2);
    s1_chm <= ch_m;
    s1_cs  <= in_text_s && (scol < 10);
    s1_gxs <= 3'(scol / 2);
    s1_gys <= 3'(slrow / 2);
    s1_chs <= ch_s;
end

// ----------------------------------------------------------------------------
// Stage 2 (t+2): font lookup for text and shadow
// ----------------------------------------------------------------------------

logic [4:0] frow_m;
logic [4:0] frow_s;
logic       bit_m;
logic       bit_s;

assign frow_m = FONT[int'(s1_chm) * 7 + int'(s1_gym)];
assign frow_s = FONT[int'(s1_chs) * 7 + int'(s1_gys)];
assign bit_m  = frow_m[4 - int'(s1_gxm)];
assign bit_s  = frow_s[4 - int'(s1_gxs)];

logic       s2_in;
logic       s2_box;
logic       s2_lab;
logic [2:0] s2_bev;
logic       s2_om;     // text pixel
logic       s2_os;     // shadow pixel

always_ff @(posedge px_clk) begin
    s2_in  <= s1_in;
    s2_box <= s1_box;
    s2_lab <= s1_lab;
    s2_bev <= s1_bev;
    s2_om  <= s1_cm && bit_m;
    s2_os  <= s1_cs && bit_s;
end

// ----------------------------------------------------------------------------
// Stage 3 (t+3): colour select, then a three-stage delay line to reach t+6
// Priority: text, then shadow, then the bevelled panel
// ----------------------------------------------------------------------------

logic [23:0] pix_rgb;

always_comb begin
    if (s2_om)
        pix_rgb = s2_lab ? COL_GOLD : COL_WHITE;
    else if (s2_os)
        pix_rgb = COL_SHADOW;
    else begin
        case (s2_bev)
            BV_OUTLINE: pix_rgb = COL_OUTLINE;
            BV_LIGHT:   pix_rgb = COL_LIGHT;
            BV_DARK:    pix_rgb = COL_DARK;
            default:    pix_rgb = COL_FILL;
        endcase
    end
end

logic [24:0] c3;
logic [24:0] pipe [3];

always_ff @(posedge px_clk) begin
    if (s2_in && s2_box)
        c3 <= { 1'b1, pix_rgb };
    else
        c3 <= '0;
    pipe[0] <= c3;
    pipe[1] <= pipe[0];
    pipe[2] <= pipe[1];
end

assign { dbg_sel_o, dbg_r_o, dbg_g_o, dbg_b_o } = pipe[2];

endmodule