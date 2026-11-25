`include "fixp_pkg.svh"

`default_nettype none

// Heading of the view direction, 1024 units per turn:
// 0 = +x, 256 = +y, 512 = -x, 768 = -y.
// Once per frame: sample -> prep -> 8 divider steps -> angle.
// The result is published on load_i (frame start), so the sky never changes mid-frame.
module view_heading
    import fixp_pkg::*;
(
    input  var logic         clk,
    input  var logic         rst,
    input  var logic         sample_i,   // pulse at frame end: capture the direction
    input  var logic         load_i,     // pulse at frame start: publish the result
    input  var ray_fixp_t    dir_x_i,
    input  var ray_fixp_t    dir_y_i,
    output var logic [9:0]   heading_o
);

// ATAN_TAB[q] = atan(q / 256) in 1024 units per turn, q = 0..256
function automatic logic [256:0][9:0] gen_atan_tab();
    logic [256:0][9:0] tab;
    real v;
    for (int i = 0; i <= 256; i++) begin
        v = $atan(real'(i) / 256.0) * 1024.0 / (2.0 * 3.141592653589793);
        tab[i] = 10'(int'(v + 0.5));
    end
    return tab;
endfunction

localparam logic [256:0][9:0] ATAN_TAB = gen_atan_tab();

function automatic logic [11:0] abs12(input logic [11:0] v);
    return v[11] ? (12'd0 - v) : v;
endfunction

logic [1:0]  ph;          // 0 idle, 1 prep, 2 divide, 3 angle
logic [11:0] xq;
logic [11:0] yq;
logic        sx_q;        // x is negative
logic        sy_q;        // y is negative
logic        yle_q;       // |y| <= |x|
logic [11:0] den_q;       // larger magnitude
logic [12:0] rem_q;       // divider remainder
logic [8:0]  quo_q;       // atan ratio, 0..256
logic [3:0]  cnt_q;
logic [9:0]  res_q;
logic [9:0]  heading_q;

logic [11:0] ax_w;
logic [11:0] ay_w;
logic [11:0] min_w;
logic [11:0] max_w;
logic        yle_w;
logic [12:0] t_w;
logic [9:0]  a_w;
logic [9:0]  th0_w;
logic [9:0]  angle_w;

assign ax_w   = abs12(xq);
assign ay_w   = abs12(yq);
assign yle_w  = (ay_w <= ax_w);
assign min_w  = yle_w ? ay_w : ax_w;
assign max_w  = yle_w ? ax_w : ay_w;
assign t_w    = {rem_q[11:0], 1'b0};
assign a_w    = ATAN_TAB[quo_q];
assign th0_w  = yle_q ? a_w : (10'd256 - a_w);

// Quadrant: {y negative, x negative}
always_comb begin
    case ({sy_q, sx_q})
        2'b00:   angle_w = th0_w;
        2'b01:   angle_w = 10'd512 - th0_w;
        2'b11:   angle_w = 10'd512 + th0_w;
        default: angle_w = 10'd0   - th0_w;
    endcase
end

always_ff @(posedge clk)
    if (rst) begin
        ph        <= 2'd0;
        res_q     <= '0;
        heading_q <= '0;
    end else begin
        if (load_i)
            heading_q <= res_q;

        case (ph)
            2'd0: if (sample_i) begin
                xq <= dir_x_i;
                yq <= dir_y_i;
                ph <= 2'd1;
            end

            2'd1: begin
                sx_q  <= xq[11];
                sy_q  <= yq[11];
                yle_q <= yle_w;
                den_q <= max_w;
                rem_q <= {1'b0, min_w};
                quo_q <= (min_w == max_w) ? 9'd256 : 9'd0;
                cnt_q <= 4'd8;
                ph    <= (min_w == max_w) ? 2'd3 : 2'd2;
            end

            2'd2: begin
                if (t_w >= {1'b0, den_q}) begin
                    rem_q <= t_w - {1'b0, den_q};
                    quo_q <= {quo_q[7:0], 1'b1};
                end else begin
                    rem_q <= t_w;
                    quo_q <= {quo_q[7:0], 1'b0};
                end
                cnt_q <= cnt_q - 4'd1;
                if (cnt_q == 4'd1)
                    ph <= 2'd3;
            end

            2'd3: begin
                res_q <= angle_w;
                ph    <= 2'd0;
            end
        endcase
    end

assign heading_o = heading_q;

endmodule

`resetall