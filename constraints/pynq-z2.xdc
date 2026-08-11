## System Clock
set_property -dict { PACKAGE_PIN H16 IOSTANDARD LVCMOS33 } [get_ports { sysclk }]
create_clock -add -name sys_clk_pin -period 8.00 -waveform {0 4} [get_ports { sysclk }]



## LEDs
set_property -dict { PACKAGE_PIN R14 IOSTANDARD LVCMOS33 } [get_ports { led0_o }]

## Buttons
set_property -dict { PACKAGE_PIN D19 IOSTANDARD LVCMOS33 } [get_ports { btn_i[0] }]
set_property -dict { PACKAGE_PIN D20 IOSTANDARD LVCMOS33 } [get_ports { btn_i[1] }]
set_property -dict { PACKAGE_PIN L20 IOSTANDARD LVCMOS33 } [get_ports { btn_i[2] }]
set_property -dict { PACKAGE_PIN L19 IOSTANDARD LVCMOS33 } [get_ports { btn_i[3] }]

## Switches
set_property -dict { PACKAGE_PIN M20 IOSTANDARD LVCMOS33 } [get_ports { sw_i[0] }]
set_property -dict { PACKAGE_PIN M19 IOSTANDARD LVCMOS33 } [get_ports { sw_i[1] }]

## HDMI TX
set_property -dict { PACKAGE_PIN L17  IOSTANDARD TMDS_33  } [get_ports { tmds_clk_n }];
set_property -dict { PACKAGE_PIN L16  IOSTANDARD TMDS_33  } [get_ports { tmds_clk_p }];
set_property -dict { PACKAGE_PIN K18  IOSTANDARD TMDS_33  } [get_ports { tmds_data_n[0] }];
set_property -dict { PACKAGE_PIN K17  IOSTANDARD TMDS_33  } [get_ports { tmds_data_p[0] }];
set_property -dict { PACKAGE_PIN J19  IOSTANDARD TMDS_33  } [get_ports { tmds_data_n[1] }];
set_property -dict { PACKAGE_PIN K19  IOSTANDARD TMDS_33  } [get_ports { tmds_data_p[1] }];
set_property -dict { PACKAGE_PIN H18  IOSTANDARD TMDS_33  } [get_ports { tmds_data_n[2] }];
set_property -dict { PACKAGE_PIN J18  IOSTANDARD TMDS_33  } [get_ports { tmds_data_p[2] }];
set_property -dict { PACKAGE_PIN R19  IOSTANDARD LVCMOS33 } [get_ports { hdmi_out_hpd }];
