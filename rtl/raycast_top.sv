`include "fixp_pkg.svh"
`include "tex_pkg.svh"
`include "dvi_pkg.svh"

`default_nettype none

module raycast_top #(
    parameter real MOVEMENT_SPEED = 0.8,
    parameter real ROTATION_SPEED = 0.4
) (
    input  var logic       px_clk,
    input  var logic       rst,

    // Key input
    input  var logic       key_forward_i,
    input  var logic       key_backward_i,
    input  var logic       key_left_i,
    input  var logic       key_right_i,
    input  var logic       key_sprint_i,
    input  var logic       key_rotate_left_i,
    input  var logic       key_rotate_right_i,
    input  var logic       key_view_i,        // V: toggle first / third person
    input  var logic       key_c_i,           // C: front view toggle

    // Pixel coordinates from DVI controller
    input  var logic [dvi_pkg::W_H_RES-1:0] px_x_i,
    input  var logic [dvi_pkg::W_V_RES-1:0] px_y_i,
    input  var logic       in_range_i,

    // RGB pixel output
    output var logic [dvi_pkg::W_COLOR-1:0] red_o,
    output var logic [dvi_pkg::W_COLOR-1:0] green_o,
    output var logic [dvi_pkg::W_COLOR-1:0] blue_o
);

import fixp_pkg::*;
import tex_pkg::W_NUM_TEX;
import dvi_pkg::FRAME_WIDTH;
import dvi_pkg::FRAME_HEIGHT;
import dvi_pkg::W_H_RES;
import dvi_pkg::W_V_RES;
import dvi_pkg::W_COLOR;
import dvi_pkg::DEL_CYCLES;

// ----------------------------------------------------------------------------
// Local parameters declaration
// ----------------------------------------------------------------------------

localparam int unsigned MAP_SIDE   = 32;
localparam int unsigned MAP_SIZE   = MAP_SIDE * MAP_SIDE;
localparam int unsigned W_MAP_ADDR = $clog2(MAP_SIZE);

// ----------------------------------------------------------------------------
// Local types declaration
// ----------------------------------------------------------------------------

typedef logic [W_MAP_ADDR-1:0] map_addr_t;

// ----------------------------------------------------------------------------
// Local signals declaration
// ----------------------------------------------------------------------------

logic [W_NUM_TEX-1:0] map [MAP_SIZE];
map_addr_t            map_addr;
logic [POS_W_INT-1:0] map_x;
logic [POS_W_INT-1:0] map_y;
logic [POS_W_INT-1:0] render_map_x;
logic [POS_W_INT-1:0] render_map_y;
logic [POS_W_INT-1:0] controls_map_x;
logic [POS_W_INT-1:0] controls_map_y;
logic [W_NUM_TEX-1:0] texture;

// Colour from the renderer, before the mini-map overlay is applied
logic [W_COLOR-1:0]   rc_red;
logic [W_COLOR-1:0]   rc_green;
logic [W_COLOR-1:0]   rc_blue;

// 1 where the renderer draws open ceiling (the sky replaces it)
logic                 sky_mask;
// 1 where the renderer draws open ground (the grass floor replaces it)
logic                 floor_mask;

logic                 lookup_render;
logic                 wall_hit;



logic                 frame_start;
logic                 frame_done;

pos_fixp_t            pos_x;
pos_fixp_t            pos_y;
ray_fixp_t            dir_x;
ray_fixp_t            dir_y;

// Position used by the renderer: the player position, or the third-person camera
pos_fixp_t            render_pos_x;
pos_fixp_t            render_pos_y;
ray_fixp_t            plane_x;
ray_fixp_t            plane_y;
// camera orbit and view direction (declared before first use)
ray_fixp_t            cam_dir_x;
ray_fixp_t            cam_dir_y;
ray_fixp_t            cam_plane_x;
ray_fixp_t            cam_plane_y;
ray_fixp_t            view_dir_x;
ray_fixp_t            view_dir_y;
ray_fixp_t            view_plane_x;
ray_fixp_t            view_plane_y;
ray_fixp_t            pull_x;
ray_fixp_t            pull_y;

// ----------------------------------------------------------------------------
// ROM initialization
// ----------------------------------------------------------------------------

// Cocotb runs simulation from sim_build directory, so it has different
// relative path to the memfiles
`ifdef SIMULATION
    initial $readmemh("../memfiles/map.mem", map);
`else
    initial $readmemh("memfiles/map.mem", map);
`endif

// ----------------------------------------------------------------------------
// Manage access to map lookup memory
// ----------------------------------------------------------------------------

assign map_addr = (map_addr_t'(map_y) * map_addr_t'(MAP_SIDE)) + map_addr_t'(map_x);

always_ff @(posedge px_clk)
    texture <= map[map_addr];

assign frame_start = (px_x_i == '0) && (px_y_i == '0) && in_range_i;
assign frame_done  = (px_x_i == FRAME_WIDTH - 1) && (px_y_i == FRAME_HEIGHT - 1);

always_ff @(posedge px_clk)
    if (rst)
        lookup_render <= '1;
    else if (frame_start)
        lookup_render <= '1;
    else if (frame_done)
        lookup_render <= '0;

assign map_x = lookup_render ? render_map_x : controls_map_x;
assign map_y = lookup_render ? render_map_y : controls_map_y;

assign wall_hit = texture != '0;

// ----------------------------------------------------------------------------
// Main raycast components
// ----------------------------------------------------------------------------

render render (
    .clk            (px_clk      ),
    .rst            (rst         ),

    .px_x_i         (px_x_i      ),
    .px_y_i         (px_y_i      ),
    .in_range_i     (in_range_i  ),
    .new_frame_i    (frame_start ),
    .red_o          (rc_red      ),
    .green_o        (rc_green    ),
    .blue_o         (rc_blue     ),
    .sky_o          (sky_mask    ),
    .floor_o        (floor_mask  ),

    .lookup_map_x_o (render_map_x),
    .lookup_map_y_o (render_map_y),
    .texture_i      (texture     ),

    .pos_x_i        (render_pos_x),
    .pos_y_i        (render_pos_y),

    .dir_x_i        (view_dir_x  ),
    .dir_y_i        (view_dir_y  ),

    .plane_x_i      (view_plane_x),
    .plane_y_i      (view_plane_y)
);

controls #(
    .MOVEMENT_SPEED (MOVEMENT_SPEED),
    .ROTATION_SPEED (ROTATION_SPEED)
) controls (
    .clk                (px_clk            ),
    .rst                (rst               ),

    .key_forward_i      (key_forward_i     ),
    .key_backward_i     (key_backward_i    ),
    .key_left_i         (key_left_i        ),
    .key_right_i        (key_right_i       ),
    .key_sprint_i      (key_sprint_i      ),
    .key_rotate_left_i  (key_rotate_left_i ),
    .key_rotate_right_i (key_rotate_right_i),

    .update_start_i     (frame_done        ),

    .lookup_map_x_o     (controls_map_x    ),
    .lookup_map_y_o     (controls_map_y    ),
    .wall_hit_i         (wall_hit          ),

    .pos_x_o            (pos_x             ),
    .pos_y_o            (pos_y             ),

    .dir_x_o            (dir_x             ),
    .dir_y_o            (dir_y             ),

    .plane_x_o          (plane_x           ),
    .plane_y_o          (plane_y           )
);



// ============================================================================
// VIEW MODE, THIRD-PERSON CAMERA, AND PLAYER SPRITE
// First person: the normal view, sprite hidden.
// Third person: the camera is pulled back behind the player, and the sprite is
// drawn at the bottom centre of the screen.
// ============================================================================

// ---- View toggle: one press of V (rising edge) flips the view ---------------
logic third_person;
logic key_view_q;
logic key_c_q;
logic c_edge;
assign c_edge = key_c_i && !key_c_q;

always_ff @(posedge px_clk)
    if (rst) begin
        third_person <= 1'b0;
        key_view_q   <= 1'b0;
        key_c_q      <= 1'b0;
    end else begin
        key_view_q <= key_view_i;
        key_c_q    <= key_c_i;
        if (key_view_i && !key_view_q)
            third_person <= ~third_person;
        if (c_edge)                       // C always selects third person
            third_person <= 1'b1;
    end

// ---- Camera orbit (C) ------------------------------------------------------
// psi: camera position angle around the player (0 = behind, 512 = in front).
// Changed only by C, one step per frame, by the shorter way round. The camera always
// looks at the player. Q and E orbit has been removed; the bits are used for strafe.
localparam logic [9:0] ORB_STEP  = 10'd7;
localparam logic [9:0] ORB_FRONT = 10'd512;
localparam logic [9:0] ORB_BACK  = 10'd0;

function automatic logic signed [1023:0][11:0] gen_cos_tab();
    logic signed [1023:0][11:0] tab;
    real v;
    for (int i = 0; i < 1024; i++) begin
        v = $cos(2.0 * 3.141592653589793 * real'(i) / 1024.0) * 1024.0;
        tab[i] = 12'(int'((v < 0.0) ? (v - 0.5) : (v + 0.5)));
    end
    return tab;
endfunction

function automatic logic signed [1023:0][11:0] gen_sin_tab();
    logic signed [1023:0][11:0] tab;
    real v;
    for (int i = 0; i < 1024; i++) begin
        v = $sin(2.0 * 3.141592653589793 * real'(i) / 1024.0) * 1024.0;
        tab[i] = 12'(int'((v < 0.0) ? (v - 0.5) : (v + 0.5)));
    end
    return tab;
endfunction

localparam logic signed [1023:0][11:0] COS_TAB = gen_cos_tab();
localparam logic signed [1023:0][11:0] SIN_TAB = gen_sin_tab();
localparam ray_fixp_t                  PLANE_COEFF_FIX = `REAL_TO_FIXP(0.66, ray_fixp_t);

logic [9:0] psi;
logic [9:0] psi_tgt;
logic [9:0] psi_up;
logic [9:0] psi_dn;
logic [9:0] psi_gf;
logic [9:0] psi_gb;
logic       psi_settled;
logic       cam_front;

assign psi_up      = psi + ORB_STEP;
assign psi_dn      = psi - ORB_STEP;
assign psi_gf      = psi_tgt - psi;
assign psi_gb      = psi - psi_tgt;
assign psi_settled = (psi == psi_tgt);
assign cam_front   = psi[8] ^ psi[9];      // camera in the front half (psi in 256..767)

always_ff @(posedge px_clk)
    if (rst) begin
        psi     <= ORB_BACK;
        psi_tgt <= ORB_BACK;
    end else begin
        if (c_edge)
            psi_tgt <= (psi_tgt == ORB_FRONT) ? ORB_BACK : ORB_FRONT;
        if (frame_done && !psi_settled) begin
            if (psi_gf < 10'd512)
                psi <= (psi_gf <= ORB_STEP) ? psi_tgt : psi_up;
            else
                psi <= (psi_gb <= ORB_STEP) ? psi_tgt : psi_dn;
        end
    end

// camera direction = player direction rotated by psi (position and look direction)
logic signed [11:0] cosp_v;
logic signed [11:0] sinp_v;
ray_fixp_t          cosp_r;
ray_fixp_t          sinp_r;
assign cosp_v = COS_TAB[psi];
assign sinp_v = SIN_TAB[psi];
assign cosp_r = cosp_v;
assign sinp_r = sinp_v;
assign pull_x = `FIXP_MULT(cosp_r, dir_x, ray_fixp_t) - `FIXP_MULT(sinp_r, dir_y, ray_fixp_t);
assign pull_y = `FIXP_MULT(sinp_r, dir_x, ray_fixp_t) + `FIXP_MULT(cosp_r, dir_y, ray_fixp_t);

assign cam_dir_x   = pull_x;
assign cam_dir_y   = pull_y;
assign cam_plane_x = `FIXP_MULT(PLANE_COEFF_FIX, cam_dir_y, ray_fixp_t);
assign cam_plane_y = -`FIXP_MULT(PLANE_COEFF_FIX, cam_dir_x, ray_fixp_t);

// view used by the 3D renderer: camera in third person, player in first person
assign view_dir_x   = third_person ? cam_dir_x   : dir_x;
assign view_dir_y   = third_person ? cam_dir_y   : dir_y;
assign view_plane_x = third_person ? cam_plane_x : plane_x;
assign view_plane_y = third_person ? cam_plane_y : plane_y;

// ---- Third-person camera ----------------------------------------------------
// The camera sits 1.5 cells behind the player, along the player's direction (dir).
// The camera is used only when the cell at that point is open floor. Otherwise the
// camera stays at the player's position. The camera position is registered in two
// clock stages.
localparam int CAM_PULL = 384;                       // 1.5 cells, 8 fractional bits

logic signed [11:0]              dirx_r;
logic signed [11:0]              diry_r;
logic [POS_W_INT+POS_W_FRAC-1:0] posx_r;
logic [POS_W_INT+POS_W_FRAC-1:0] posy_r;
assign dirx_r = pull_x;
assign diry_r = pull_y;
assign posx_r = pos_x;
assign posy_r = pos_y;

int cam_xi;
int cam_yi;
int cam_cx;
int cam_cy;
logic                  cam_in;
logic [W_MAP_ADDR-1:0] cam_addr;
assign cam_xi   = int'(posx_r) - ((int'(dirx_r) * CAM_PULL) >>> 10);
assign cam_yi   = int'(posy_r) - ((int'(diry_r) * CAM_PULL) >>> 10);
assign cam_cx   = cam_xi >>> 8;
assign cam_cy   = cam_yi >>> 8;
assign cam_in   = (cam_cx >= 0) && (cam_cx < MAP_SIDE) && (cam_cy >= 0) && (cam_cy < MAP_SIDE);
assign cam_addr = { cam_cy[4:0], cam_cx[4:0] };

// stage 1: register the camera position and cell
logic [POS_W_INT+POS_W_FRAC-1:0] cam_x_s1;
logic [POS_W_INT+POS_W_FRAC-1:0] cam_y_s1;
logic                            cam_in_s1;
logic [W_MAP_ADDR-1:0]           cam_addr_s1;
always_ff @(posedge px_clk) begin
    cam_x_s1    <= (cam_xi < 0) ? '0 : cam_xi;
    cam_y_s1    <= (cam_yi < 0) ? '0 : cam_yi;
    cam_in_s1   <= cam_in;
    cam_addr_s1 <= cam_addr;
end

// stage 2: map read for the camera cell
logic [W_NUM_TEX-1:0]            cam_val;
logic [POS_W_INT+POS_W_FRAC-1:0] cam_x_s2;
logic [POS_W_INT+POS_W_FRAC-1:0] cam_y_s2;
logic                            cam_in_s2;
logic                            cam_ok;
always_ff @(posedge px_clk) begin
    cam_val   <= map[cam_addr_s1];
    cam_x_s2  <= cam_x_s1;
    cam_y_s2  <= cam_y_s1;
    cam_in_s2 <= cam_in_s1;
end
assign cam_ok = cam_in_s2 && (cam_val == '0);

pos_fixp_t cam_x_fp;
pos_fixp_t cam_y_fp;
assign cam_x_fp = cam_x_s2;
assign cam_y_fp = cam_y_s2;

assign render_pos_x = (third_person && cam_ok) ? cam_x_fp : pos_x;
assign render_pos_y = (third_person && cam_ok) ? cam_y_fp : pos_y;

// ---- Walk cycle and facing, updated once per frame -------------------------
// Walk pose changes every WALK_PERIOD frames (about 4 per second at 59.5 Hz),
// sprint every SPRINT_PERIOD frames (about 6 per second). Pose sequence:
// standing, left leg forward, standing, right leg forward.
localparam int WALK_PERIOD   = 15;
localparam int SPRINT_PERIOD = 10;
localparam int SPR_W         = 99;                   // half of the 198 px sprite
localparam int SPR_H         = 185;                  // half of the 369 px sprite
localparam int SPR_FRAME_SZ  = SPR_W * SPR_H;        // 18315
localparam int SPR_MAX_OFF   = 24;                   // strafe slide limit, pixels
localparam int SPR_X_BASE    = (FRAME_WIDTH - SPR_W) / 2;
localparam int SPR_Y0        = FRAME_HEIGHT - SPR_H;

logic [1:0] walk_phase;
int         walk_timer;
int         spr_off;
logic [2:0] spr_frame;           // 0..5, see the frame order below

// frame order in sprite_frames.mem
// 0 BACK_STAND, 1 BACK_LEFT_FWD, 2 BACK_RIGHT_FWD,
// 3 FRONT_STAND, 4 FRONT_LEFT_FWD, 5 FRONT_RIGHT_FWD

logic        moving;
logic        facing_front;
logic [1:0]  pose;
int          period;
logic [1:0]  walk_phase_n;
int          walk_timer_n;
int          spr_off_n;
logic [2:0]  spr_frame_n;

always_comb begin
    moving       = key_forward_i || key_backward_i;
    facing_front = cam_front ^ (key_backward_i && !key_forward_i);
    period       = key_sprint_i ? SPRINT_PERIOD : WALK_PERIOD;

    if (!moving) begin
        walk_phase_n = 2'd0;
        walk_timer_n = 0;
    end else if (walk_timer >= period - 1) begin
        walk_phase_n = walk_phase + 2'd1;
        walk_timer_n = 0;
    end else begin
        walk_phase_n = walk_phase;
        walk_timer_n = walk_timer + 1;
    end

    // phase 1 = left leg forward, phase 3 = right leg forward, others standing
    pose = (walk_phase_n == 2'd1) ? 2'd1 : (walk_phase_n == 2'd3) ? 2'd2 : 2'd0;
    spr_frame_n = (facing_front ? 3'd3 : 3'd0) + {1'b0, pose};

    // strafe slide: SW0 (key_left_i) slides left, SW1 (key_right_i) slides right
    if (key_left_i && !key_right_i)
        spr_off_n = (spr_off - 1 < -SPR_MAX_OFF) ? -SPR_MAX_OFF : spr_off - 1;
    else if (key_right_i && !key_left_i)
        spr_off_n = (spr_off + 1 > SPR_MAX_OFF) ? SPR_MAX_OFF : spr_off + 1;
    else if (spr_off > 0)
        spr_off_n = spr_off - 1;
    else if (spr_off < 0)
        spr_off_n = spr_off + 1;
    else
        spr_off_n = 0;
end

always_ff @(posedge px_clk)
    if (rst) begin
        walk_phase <= 2'd0;
        walk_timer <= 0;
        spr_off    <= 0;
        spr_frame  <= 3'd0;
    end else if (frame_done) begin
        walk_phase <= walk_phase_n;
        walk_timer <= walk_timer_n;
        spr_off    <= spr_off_n;
        spr_frame  <= spr_frame_n;
    end

// ---- Sprite pixel lookup: half-size sprite, nearest neighbour ---------------
logic [3:0] spr_rom [0:6*SPR_FRAME_SZ-1];
logic [23:0] spr_pal [0:15];

`ifdef SIMULATION
    initial begin
        $readmemh("../memfiles/sprite_frames.mem", spr_rom);
        $readmemh("../memfiles/sprite_pal.mem", spr_pal);
    end
`else
    initial begin
        $readmemh("memfiles/sprite_frames.mem", spr_rom);
        $readmemh("memfiles/sprite_pal.mem", spr_pal);
    end
`endif

// stage 0 (t): is this pixel inside the sprite box, and where in the ROM
int          sp_x;
int          sp_y;
int          sp_x0;
logic        sp_in;
logic [16:0] sp_addr;

assign sp_x0   = SPR_X_BASE + spr_off;
assign sp_x    = int'(px_x_i) - sp_x0;
assign sp_y    = int'(px_y_i) - SPR_Y0;
assign sp_in   = third_person && in_range_i &&
                 (sp_x >= 0) && (sp_x < SPR_W) && (sp_y >= 0) && (sp_y < SPR_H);
assign sp_addr = sp_in ? 17'(int'(spr_frame) * SPR_FRAME_SZ + sp_y * SPR_W + sp_x) : 17'd0;

// stage 1 (t+1): ROM read gives the palette index
logic [3:0] sp_idx_s1;
logic       sp_in_s1;
always_ff @(posedge px_clk) begin
    sp_idx_s1 <= spr_rom[sp_addr];
    sp_in_s1  <= sp_in;
end

// stage 2 (t+2): palette lookup; index 0 means transparent
logic [23:0] sp_rgb_s2;
logic        sp_sel_s2;
always_ff @(posedge px_clk) begin
    sp_rgb_s2 <= spr_pal[sp_idx_s1];
    sp_sel_s2 <= sp_in_s1 && (sp_idx_s1 != 4'd0);
end

// stages 3 to 6 (t+3 to t+6): delay so the sprite lines up with the renderer output
logic [24:0] sp_pipe [0:3];
always_ff @(posedge px_clk) begin
    sp_pipe[0] <= { sp_sel_s2, sp_rgb_s2 };
    for (int i = 1; i < 4; i++)
        sp_pipe[i] <= sp_pipe[i-1];
end

logic        sp_sel_d;
logic [23:0] sp_rgb_d;
assign { sp_sel_d, sp_rgb_d } = sp_pipe[3];

// base colour for the mini-map stage: sprite where drawn, else the 3D view
logic [W_COLOR-1:0] base_red;
logic [W_COLOR-1:0] base_green;
logic [W_COLOR-1:0] base_blue;


// ============================================================================
// SKY: gradient, sun and clouds on open-ceiling pixels only.
// The renderer marks those pixels (sky_mask). Walls, floor, sprite, mini-map
// and debug overlay are not changed. The heading comes from the view direction,
// so the sky turns with the camera, including in third person.
// ============================================================================

logic [9:0]  heading;
logic [9:0]  frame_cnt;
logic [23:0] sky_rgb;
logic [W_COLOR-1:0] ray_red;
logic [W_COLOR-1:0] ray_green;
logic [W_COLOR-1:0] ray_blue;

// Frame counter for the cloud drift
always_ff @(posedge px_clk)
    if (rst)
        frame_cnt <= '0;
    else if (frame_done)
        frame_cnt <= frame_cnt + 10'd1;

// Heading of the view direction, updated once per frame
view_heading view_heading_inst (
    .clk       (px_clk     ),
    .rst       (rst        ),
    .sample_i  (frame_done ),
    .load_i    (frame_start),
    .dir_x_i   (view_dir_x ),
    .dir_y_i   (view_dir_y ),
    .heading_o (heading    )
);

// The sky module registers its output, so it is fed the pixel coordinates five
// clocks late. Its output then lines up with the renderer output (t+6).
logic [W_H_RES-1:0] sky_x_d [5];
logic [W_V_RES-1:0] sky_y_d [5];

always_ff @(posedge px_clk) begin
    sky_x_d[0] <= px_x_i;
    sky_y_d[0] <= px_y_i;
    for (int i = 1; i < 5; i++) begin
        sky_x_d[i] <= sky_x_d[i-1];
        sky_y_d[i] <= sky_y_d[i-1];
    end
end

sky_renderer sky_inst (
    .clk       (px_clk      ),
    .col       (sky_x_d[4]  ),
    .row       (sky_y_d[4]  ),
    .heading   (heading     ),
    .frame_cnt (frame_cnt   ),
    .rgb       (sky_rgb     )
);


// ============================================================================
// FLOOR: grass texture on open-ground pixels (below the horizon, no wall).
// The renderer marks those pixels (floor_mask). The floor uses the same camera
// as the walls, so the two line up. Output is aligned with the renderer (t+6).
// ============================================================================

logic [23:0] floor_rgb;

floor_renderer floor_inst (
    .clk        (px_clk      ),
    .in_range_i (in_range_i  ),
    .px_x_i     (px_x_i      ),
    .px_y_i     (px_y_i      ),
    .pos_x_i    (render_pos_x),
    .pos_y_i    (render_pos_y),
    .dir_x_i    (view_dir_x  ),
    .dir_y_i    (view_dir_y  ),
    .plane_x_i  (view_plane_x),
    .plane_y_i  (view_plane_y),
    .rgb_o      (floor_rgb   )
);

// Renderer colour with the sky (ceiling) and floor substituted where the renderer marks them
assign ray_red   = sky_mask ? sky_rgb[23:16] : (floor_mask ? floor_rgb[23:16] : rc_red);
assign ray_green = sky_mask ? sky_rgb[15:8]  : (floor_mask ? floor_rgb[15:8]  : rc_green);
assign ray_blue  = sky_mask ? sky_rgb[7:0]   : (floor_mask ? floor_rgb[7:0]   : rc_blue);


// debug overlay (frame rate and position), top-right corner
logic        dbg_sel;
logic [7:0]  dbg_r;
logic [7:0]  dbg_g;
logic [7:0]  dbg_b;
debug_overlay dbg_inst (
    .px_clk        (px_clk),
    .rst           (rst),
    .px_x_i        (px_x_i),
    .px_y_i        (px_y_i),
    .in_range_i    (in_range_i),
    .frame_done_i  (frame_done),
    .pos_x_i       (posx_r),
    .pos_y_i       (posy_r),
    .dbg_sel_o     (dbg_sel),
    .dbg_r_o       (dbg_r),
    .dbg_g_o       (dbg_g),
    .dbg_b_o       (dbg_b)
);

// base colour for the mini-map stage: debug overlay, then sprite, then the 3D view, sky and floor
assign base_red   = dbg_sel ? dbg_r : (sp_sel_d ? sp_rgb_d[23:16] : ray_red);
assign base_green = dbg_sel ? dbg_g : (sp_sel_d ? sp_rgb_d[15:8]  : ray_green);
assign base_blue  = dbg_sel ? dbg_b : (sp_sel_d ? sp_rgb_d[7:0]   : ray_blue);

// ----------------------------------------------------------------------------
// Rotated, zoomed, textured mini-map overlay (top-left corner, circular)
// The map is drawn in the player's frame, the same frame as the 3D view:
//   forward (up on screen)    = dir              = (dir_x, dir_y)
//   right   (right on screen) = plane direction  = (dir_y, -dir_x)
// Each mini-map pixel is mapped to a world position and then to a map cell with the
// same indexing the DDA uses (map[y*32 + x]), so walls match the 3D view.
// Each wall cell shows one 8 x 8 texture tile, bright (no side shading). The tile is
// mm_tex8.mem: each texel is the average colour of a 4 x 4 block of the game texture,
// so one texel covers one screen pixel and the texture does not shimmer.
// Cells outside the 32 x 32 map repeat the nearest edge cell, so the circle is always
// filled. A navigation arrow is drawn at the centre. Floor and ring keep their colours.
//
// Pipeline, relative to the pixel at time t. The renderer output appears at t+6
// (DEL_CYCLES = 6), so this overlay is designed for DEL_CYCLES = 6:
//   t   : pixel offset from the centre, flags
//   t+1 : rotate the offset into the map frame
//   t+2 : add the player position, clamp to the map, cell index, texel index
//   t+3 : map ROM read (cell -> texture number)
//   t+4 : texture ROM read (texture, texel -> RGB)
//   t+5 : register the texture colour and the floor/arrow/ring colours
//   t+6 : output
// ----------------------------------------------------------------------------

localparam int          MM_X0       = 8;
localparam int          MM_Y0       = 8;
localparam int          MM_SIZE_PX  = 128;                      // diameter of the circle
localparam int          MM_R_PX     = MM_SIZE_PX / 2;           // 64
localparam int          MM_CX       = MM_X0 + MM_R_PX;          // 72
localparam int          MM_CY       = MM_Y0 + MM_R_PX;          // 72
localparam int          MM_CELL_PX  = 8;                        // 16 cells across the circle
localparam int          MM_PX_SCALE = 256 / MM_CELL_PX;         // pixel -> cell, 8 fractional bits
localparam int          MM_RING_PX  = 2;                        // width of the outline ring
localparam int          MM_AR_SIDE  = 9;                        // arrow size, 3 x the old dot
localparam int          MM_AR_X0    = MM_CX - MM_AR_SIDE / 2;
localparam int          MM_AR_Y0    = MM_CY - MM_AR_SIDE / 2;
localparam logic [80:0] MM_ARROW    = 81'h000221F0F8381C0402000;   // 9x9, row 0 at top

localparam logic [W_COLOR-1:0] MM_FLOOR_R = 8'h18;
localparam logic [W_COLOR-1:0] MM_FLOOR_G = 8'h1C;
localparam logic [W_COLOR-1:0] MM_FLOOR_B = 8'h28;
localparam logic [W_COLOR-1:0] MM_RING_R  = 8'hFF;
localparam logic [W_COLOR-1:0] MM_RING_G  = 8'hFF;
localparam logic [W_COLOR-1:0] MM_RING_B  = 8'hFF;
localparam logic [W_COLOR-1:0] MM_AR_R    = 8'h38;
localparam logic [W_COLOR-1:0] MM_AR_G    = 8'hC3;
localparam logic [W_COLOR-1:0] MM_AR_B    = 8'hFA;

// Textures for the mini-map: 7 textures, 8 x 8 texels each, 24-bit RGB
localparam int unsigned MM_NUM_TEX = 7;
localparam int unsigned MM_TEX8    = 8;
localparam int unsigned MM_TEX_SIZE = MM_NUM_TEX * MM_TEX8 * MM_TEX8;   // 448

logic [23:0] mm_tex8 [MM_TEX_SIZE];

`ifdef SIMULATION
    initial $readmemh("../memfiles/mm_tex8.mem", mm_tex8);
`else
    initial $readmemh("memfiles/mm_tex8.mem", mm_tex8);
`endif

// Camera and player values as plain integers
logic signed [11:0]                        dir_x_raw;
logic signed [11:0]                        dir_y_raw;
logic        [POS_W_INT+POS_W_FRAC-1:0]    pos_x_raw;
logic        [POS_W_INT+POS_W_FRAC-1:0]    pos_y_raw;
int                                        dirx_i;
int                                        diry_i;
int                                        posx_i;
int                                        posy_i;

// the mini-map follows the player's facing, not the camera, so Q and E orbit only the 3D view
assign dir_x_raw = dir_x;
assign dir_y_raw = dir_y;
assign pos_x_raw = pos_x;
assign pos_y_raw = pos_y;
assign dirx_i    = dir_x_raw;
assign diry_i    = dir_y_raw;
assign posx_i    = pos_x_raw;
assign posy_i    = pos_y_raw;

// ---- Stage 0 (t): pixel offset from the centre and flags ------------------
int s0_dxp;
int s0_dyp;
int s0_r2;
int s0_dx;
int s0_dy;
int s0_ar_col;
int s0_ar_row;
int s0_ar_idx;
logic s0_ar_in;
logic s0_in_disc;
logic s0_in_ring;
logic s0_is_arrow;
logic [3:0] s0_flags;      // {in_range, in_disc, in_ring, is_arrow}

assign s0_dxp  = int'(px_x_i) - MM_CX;
assign s0_dyp  = MM_CY - int'(px_y_i);
assign s0_r2   = s0_dxp * s0_dxp + s0_dyp * s0_dyp;
assign s0_dx   = s0_dxp * MM_PX_SCALE;
assign s0_dy   = s0_dyp * MM_PX_SCALE;

assign s0_in_disc = (s0_r2 < (MM_R_PX - MM_RING_PX) * (MM_R_PX - MM_RING_PX));
assign s0_in_ring = (s0_r2 >= (MM_R_PX - MM_RING_PX) * (MM_R_PX - MM_RING_PX)) &&
                    (s0_r2 <= MM_R_PX * MM_R_PX);

assign s0_ar_col   = int'(px_x_i) - MM_AR_X0;
assign s0_ar_row   = int'(px_y_i) - MM_AR_Y0;
assign s0_ar_in    = (s0_ar_col >= 0) && (s0_ar_col < MM_AR_SIDE) &&
                     (s0_ar_row >= 0) && (s0_ar_row < MM_AR_SIDE);
assign s0_ar_idx   = s0_ar_in ? (s0_ar_row * MM_AR_SIDE + s0_ar_col) : 0;
assign s0_is_arrow = s0_in_disc && s0_ar_in && MM_ARROW[s0_ar_idx];

assign s0_flags    = { in_range_i, s0_in_disc, s0_in_ring, s0_is_arrow };

// ---- Stage 1 (t+1): rotate the offset into the map frame ------------------
int s1_dx;
int s1_dy;
logic [3:0] s1_flags;
int rot_x_next;
int rot_y_next;

always_ff @(posedge px_clk) begin
    s1_dx    <= s0_dx;
    s1_dy    <= s0_dy;
    s1_flags <= s0_flags;
end

// world offset = dx * right + dy * dir, with right = (dir_y, -dir_x); 8 fractional bits
assign rot_x_next = (s1_dx * diry_i + s1_dy * dirx_i) >>> 10;
assign rot_y_next = (-s1_dx * dirx_i + s1_dy * diry_i) >>> 10;

// ---- Stage 2 (t+2): player position, clamp, cell and texel index ----------
int s2_wx;
int s2_wy;
logic [3:0] s2_flags;

always_ff @(posedge px_clk) begin
    s2_wx    <= rot_x_next + posx_i;
    s2_wy    <= rot_y_next + posy_i;
    s2_flags <= s1_flags;
end

int s2_ix;
int s2_iy;
int s2_ixc;
int s2_iyc;
logic [W_MAP_ADDR-1:0] s2_addr;
logic [2:0]            s2_tx;   // texel column: top 3 of the 8 fractional bits
logic [2:0]            s2_ty;   // texel row

assign s2_ix   = s2_wx >>> 8;
assign s2_iy   = s2_wy >>> 8;
assign s2_ixc  = (s2_ix < 0) ? 0 : ((s2_ix > MAP_SIDE - 1) ? MAP_SIDE - 1 : s2_ix);
assign s2_iyc  = (s2_iy < 0) ? 0 : ((s2_iy > MAP_SIDE - 1) ? MAP_SIDE - 1 : s2_iy);
assign s2_addr = { s2_iyc[4:0], s2_ixc[4:0] };
assign s2_tx   = s2_wx[7:5];
assign s2_ty   = s2_wy[7:5];

// ---- Stage 3 (t+3): map ROM read (cell -> texture number) ------------------
logic [3:0]            s3_flags;
logic [W_MAP_ADDR-1:0] s3_addr;
logic [2:0]            s3_tx;
logic [2:0]            s3_ty;
logic [W_NUM_TEX-1:0]  mm_cell;
logic [3:0]            s4_flags;
logic [2:0]            s4_tx;
logic [2:0]            s4_ty;

always_ff @(posedge px_clk) begin
    s3_addr  <= s2_addr;
    s3_tx    <= s2_tx;
    s3_ty    <= s2_ty;
    s3_flags <= s2_flags;

    mm_cell  <= map[s3_addr];
    s4_tx    <= s3_tx;
    s4_ty    <= s3_ty;
    s4_flags <= s3_flags;
end

// ---- Stage 4 (t+4): texture ROM read; floor, arrow and ring colours -------
logic                 s4_wall;
logic                 s4_oth_sel;
logic [W_COLOR-1:0]   s4_oth_r;
logic [W_COLOR-1:0]   s4_oth_g;
logic [W_COLOR-1:0]   s4_oth_b;
logic [8:0]           s4_tex_addr;   // 0 to 447
logic [23:0]          mm_tex_rgb;

always_comb begin
    s4_wall    = s4_flags[3] && s4_flags[2] && !s4_flags[0] && (mm_cell != '0);
    s4_oth_sel = 1'b0;
    s4_oth_r   = '0;
    s4_oth_g   = '0;
    s4_oth_b   = '0;
    if (s4_flags[3]) begin
        if (s4_flags[0]) begin                              // arrow
            s4_oth_sel = 1'b1;
            s4_oth_r   = MM_AR_R;
            s4_oth_g   = MM_AR_G;
            s4_oth_b   = MM_AR_B;
        end else if (s4_flags[2] && (mm_cell == '0)) begin  // floor
            s4_oth_sel = 1'b1;
            s4_oth_r   = MM_FLOOR_R;
            s4_oth_g   = MM_FLOOR_G;
            s4_oth_b   = MM_FLOOR_B;
        end else if (s4_flags[1]) begin                     // outline ring
            s4_oth_sel = 1'b1;
            s4_oth_r   = MM_RING_R;
            s4_oth_g   = MM_RING_G;
            s4_oth_b   = MM_RING_B;
        end
    end
end

// texture index 0..6 (map value minus 1), then the 8 x 8 texel address
assign s4_tex_addr = s4_wall ? 9'((int'(mm_cell) - 1) * (MM_TEX8 * MM_TEX8) + int'(s4_ty) * MM_TEX8 + int'(s4_tx)) : 9'd0;

always_ff @(posedge px_clk)
    mm_tex_rgb <= mm_tex8[s4_tex_addr];

// ---- Stage 5 (t+5): register the flags and the floor/arrow/ring colours ---
logic                 s5_wall;
logic                 s5_oth_sel;
logic [W_COLOR-1:0]   s5_oth_r;
logic [W_COLOR-1:0]   s5_oth_g;
logic [W_COLOR-1:0]   s5_oth_b;

always_ff @(posedge px_clk) begin
    s5_wall    <= s4_wall;
    s5_oth_sel <= s4_oth_sel;
    s5_oth_r   <= s4_oth_r;
    s5_oth_g   <= s4_oth_g;
    s5_oth_b   <= s4_oth_b;
end

// ---- Stage 6 (t+6): output, aligned with the renderer ----------------------
// mm_tex_rgb is available at t+5 together with the s5_* values, so register it once more
logic                 s6_wall;
logic                 s6_oth_sel;
logic [W_COLOR-1:0]   s6_oth_r;
logic [W_COLOR-1:0]   s6_oth_g;
logic [W_COLOR-1:0]   s6_oth_b;
logic [23:0]          s6_tex_rgb;

always_ff @(posedge px_clk) begin
    s6_wall    <= s5_wall;
    s6_oth_sel <= s5_oth_sel;
    s6_oth_r   <= s5_oth_r;
    s6_oth_g   <= s5_oth_g;
    s6_oth_b   <= s5_oth_b;
    s6_tex_rgb <= mm_tex_rgb;
end

always_comb begin
    if (s6_wall) begin
        red_o   = s6_tex_rgb[23:16];
        green_o = s6_tex_rgb[15:8];
        blue_o  = s6_tex_rgb[7:0];
    end else if (s6_oth_sel) begin
        red_o   = s6_oth_r;
        green_o = s6_oth_g;
        blue_o  = s6_oth_b;
    end else begin
        red_o   = base_red;
        green_o = base_green;
        blue_o  = base_blue;
    end
end

endmodule
`resetall