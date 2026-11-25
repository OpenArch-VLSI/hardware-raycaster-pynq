`default_nettype none
`include "dvi_pkg.svh"

module pynq_z2_top #(
    parameter bit TEST_PATTERN_MODE = 0
) (
    input  var logic       sysclk,
    input  var logic [3:0] btn_i,
    input  var logic [1:0] sw_i,

    output var logic [2:0] tmds_data_p,
    output var logic [2:0] tmds_data_n,
    output var logic       tmds_clk_p,
    output var logic       tmds_clk_n,
    input  var logic [0:0] hdmi_out_hpd,
    output var logic       led0_o
);

    // HPD is asserted by the monitor toward the source; this design only reads it and doesn't act on it yet.

    // Map buttons and switches for future use, not used in test pattern
    // (Removed orphaned keys bus per Issue 1)

    // Clock Generation
    logic clkfbout, clkfbout_buf;
    logic pll_locked;
    logic clk_125_unbuf, clk_25_unbuf;
    logic serial_clk, pixel_clk;
    
    MMCME2_ADV #(
        .BANDWIDTH            ("OPTIMIZED"),
        .CLKOUT4_CASCADE      ("FALSE"),
        .COMPENSATION         ("ZHOLD"),
        .STARTUP_WAIT         ("FALSE"),
        .DIVCLK_DIVIDE        (1),
        .CLKFBOUT_MULT_F      (8.000), // 125 * 8 = 1000 MHz
        .CLKFBOUT_PHASE       (0.000),
        .CLKFBOUT_USE_FINE_PS ("FALSE"),
        .CLKOUT0_DIVIDE_F     (8.000), // 1000 / 8 = 125 MHz
        .CLKOUT0_PHASE        (0.000),
        .CLKOUT0_DUTY_CYCLE   (0.500),
        .CLKOUT0_USE_FINE_PS  ("FALSE"),
        .CLKOUT1_DIVIDE       (40),    // 1000 / 40 = 25 MHz
        .CLKOUT1_PHASE        (0.000),
        .CLKOUT1_DUTY_CYCLE   (0.500),
        .CLKOUT1_USE_FINE_PS  ("FALSE"),
        .CLKIN1_PERIOD        (8.000)  // 125 MHz
    ) mmcme2_inst (
        .CLKFBOUT            (clkfbout),
        .CLKFBOUTB           (),
        .CLKOUT0             (clk_125_unbuf),
        .CLKOUT0B            (),
        .CLKOUT1             (clk_25_unbuf),
        .CLKOUT1B            (),
        .CLKOUT2             (),
        .CLKOUT2B            (),
        .CLKOUT3             (),
        .CLKOUT3B            (),
        .CLKOUT4             (),
        .CLKOUT5             (),
        .CLKOUT6             (),
        .CLKFBIN             (clkfbout_buf),
        .CLKIN1              (sysclk),
        .CLKIN2              (1'b0),
        .CLKINSEL            (1'b1),
        .DADDR               (7'h0),
        .DCLK                (1'b0),
        .DEN                 (1'b0),
        .DI                  (16'h0),
        .DO                  (),
        .DRDY                (),
        .DWE                 (1'b0),
        .PSCLK               (1'b0),
        .PSEN                (1'b0),
        .PSINCDEC            (1'b0),
        .PSDONE              (),
        .LOCKED              (pll_locked),
        .CLKINSTOPPED        (),
        .CLKFBSTOPPED        (),
        .PWRDWN              (1'b0),
        .RST                 (1'b0)
    );

    BUFG clkf_buf (.I(clkfbout), .O(clkfbout_buf));
    BUFG clk125_buf (.I(clk_125_unbuf), .O(serial_clk));
    BUFG clk25_buf (.I(clk_25_unbuf), .O(pixel_clk));

    // Reset Logic
    logic [7:0] power_on_rst_cnt = '1;
    logic rst;

    always_ff @(posedge pixel_clk) begin
        if (pll_locked && power_on_rst_cnt != '0) begin
            power_on_rst_cnt <= power_on_rst_cnt - 1'b1;
        end
    end
    
    assign rst = !pll_locked || (power_on_rst_cnt != '0);
    
    // Debug MMCM lock status
    assign led0_o = pll_locked;

    // Input synchronization and debouncing (Buttons and Switches)
    logic [3:0] btn_sync_0, btn_sync_1, btn_deb;
    logic [1:0] sw_sync_0,  sw_sync_1,  sw_deb;
    logic [15:0] debounce_cnt;
    // Keyboard bits from the PS AXI GPIO. Declared here, before first use
    // in the synchronizer below (was previously declared after its use).
    logic [8:0] axi_gpio_keys;
    // 2-FF synchronizer for the PS/AXI-domain keyboard bits, mirroring the
    // treatment already given to the physical btn_i/sw_i inputs, since
    // axi_gpio_keys is asynchronous to pixel_clk.
    logic [8:0] axi_gpio_keys_sync0, axi_gpio_keys_sync1;
    always_ff @(posedge pixel_clk) begin
        if (rst) begin
            btn_sync_0 <= '0;
            btn_sync_1 <= '0;
            btn_deb    <= '0;
            sw_sync_0  <= '0;
            sw_sync_1  <= '0;
            sw_deb     <= '0;
            debounce_cnt <= '0;
            axi_gpio_keys_sync0 <= '0;
            axi_gpio_keys_sync1 <= '0;
        end else begin
            btn_sync_0 <= btn_i;
            btn_sync_1 <= btn_sync_0;
            sw_sync_0  <= sw_i;
            sw_sync_1  <= sw_sync_0;
            debounce_cnt <= debounce_cnt + 16'd1;
            if (debounce_cnt == 16'hFFFF) begin
                btn_deb <= btn_sync_1;
                sw_deb  <= sw_sync_1;
            end
            axi_gpio_keys_sync0 <= axi_gpio_keys;
            axi_gpio_keys_sync1 <= axi_gpio_keys_sync0;
        end
    end


    // Test pattern logic
    logic [dvi_pkg::W_H_RES-1:0] x;
    logic [dvi_pkg::W_V_RES-1:0] y;
    logic in_range;

    logic [7:0] tp_red, tp_green, tp_blue;

    always_comb begin
        if (x < 213) begin
            tp_red   = 8'hFF;
            tp_green = 8'h00;
            tp_blue  = 8'h00;
        end else if (x < 426) begin
            tp_red   = 8'h00;
            tp_green = 8'hFF;
            tp_blue  = 8'h00;
        end else begin
            tp_red   = 8'h00;
            tp_green = 8'h00;
            tp_blue  = 8'hFF;
        end
    end

    // PS Subsystem and Keyboard Input
    ps_subsys_wrapper ps_subsys_inst (
        .ps_keys_o (axi_gpio_keys)
    );

    // Raycast logic
    logic [7:0] rc_red, rc_green, rc_blue;
    raycast_top #(
        .MOVEMENT_SPEED (0.05),  // about 30% faster than 0.04 (forward, backward, strafe)
        .ROTATION_SPEED (0.04)   // 0.04 rad/frame (about 136 deg/s); smooth, every frame
    ) raycast_inst (
        .px_clk             (pixel_clk),
        .rst                (rst),
        .key_forward_i      (btn_deb[0] | axi_gpio_keys_sync1[0]),
        .key_backward_i     (btn_deb[1] | axi_gpio_keys_sync1[1]),
        .key_left_i         (sw_deb[0] | axi_gpio_keys_sync1[6]),   // SW0 or controller L1
        .key_right_i        (sw_deb[1] | axi_gpio_keys_sync1[7]),   // SW1 or controller R1
        .key_view_i         (axi_gpio_keys_sync1[5]),
        .key_c_i            (axi_gpio_keys_sync1[8]),
        .key_sprint_i       (axi_gpio_keys_sync1[4]),
        .key_rotate_left_i  (btn_deb[2] | axi_gpio_keys_sync1[2]),
        .key_rotate_right_i (btn_deb[3] | axi_gpio_keys_sync1[3]),
        .px_x_i             (x),
        .px_y_i             (y),
        .in_range_i         (in_range),
        .red_o              (rc_red),
        .green_o            (rc_green),
        .blue_o             (rc_blue)
    );

    logic [7:0] red, green, blue;
    assign red   = TEST_PATTERN_MODE ? tp_red   : rc_red;
    assign green = TEST_PATTERN_MODE ? tp_green : rc_green;
    assign blue  = TEST_PATTERN_MODE ? tp_blue  : rc_blue;

    dvi_top dvi_top_inst (
        .serial_clk  (serial_clk),
        .pixel_clk   (pixel_clk),
        .rst         (rst),
        .red_i       (red),
        .green_i     (green),
        .blue_i      (blue),
        .x_o         (x),
        .y_o         (y),
        .in_range_o  (in_range),
        .tmds_data_p (tmds_data_p),
        .tmds_data_n (tmds_data_n),
        .tmds_clk_p  (tmds_clk_p),
        .tmds_clk_n  (tmds_clk_n)
    );

endmodule
`resetall