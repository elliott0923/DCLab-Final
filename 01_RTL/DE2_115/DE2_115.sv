module DE2_115 (
	input CLOCK_50,
	input CLOCK2_50,
	input CLOCK3_50,
	input ENETCLK_25,
	input SMA_CLKIN,
	output SMA_CLKOUT,
	output [8:0] LEDG,
	output [17:0] LEDR,
	input [3:0] KEY,
	input [17:0] SW,
	output [6:0] HEX0,
	output [6:0] HEX1,
	output [6:0] HEX2,
	output [6:0] HEX3,
	output [6:0] HEX4,
	output [6:0] HEX5,
	output [6:0] HEX6,
	output [6:0] HEX7,
	output LCD_BLON,
	inout [7:0] LCD_DATA,
	output LCD_EN,
	output LCD_ON,
	output LCD_RS,
	output LCD_RW,
	output UART_CTS,
	input UART_RTS,
	input UART_RXD,
	output UART_TXD,
	inout PS2_CLK,
	inout PS2_DAT,
	inout PS2_CLK2,
	inout PS2_DAT2,
	output SD_CLK,
	inout SD_CMD,
	inout [3:0] SD_DAT,
	input SD_WP_N,
	output [7:0] VGA_B,
	output VGA_BLANK_N,
	output VGA_CLK,
	output [7:0] VGA_G,
	output VGA_HS,
	output [7:0] VGA_R,
	output VGA_SYNC_N,
	output VGA_VS,
	input AUD_ADCDAT,
	inout AUD_ADCLRCK,
	inout AUD_BCLK,
	output AUD_DACDAT,
	inout AUD_DACLRCK,
	output AUD_XCK,
	output EEP_I2C_SCLK,
	inout EEP_I2C_SDAT,
	output I2C_SCLK,
	inout I2C_SDAT,
	output ENET0_GTX_CLK,
	input ENET0_INT_N,
	output ENET0_MDC,
	input ENET0_MDIO,
	output ENET0_RST_N,
	input ENET0_RX_CLK,
	input ENET0_RX_COL,
	input ENET0_RX_CRS,
	input [3:0] ENET0_RX_DATA,
	input ENET0_RX_DV,
	input ENET0_RX_ER,
	input ENET0_TX_CLK,
	output [3:0] ENET0_TX_DATA,
	output ENET0_TX_EN,
	output ENET0_TX_ER,
	input ENET0_LINK100,
	output ENET1_GTX_CLK,
	input ENET1_INT_N,
	output ENET1_MDC,
	input ENET1_MDIO,
	output ENET1_RST_N,
	input ENET1_RX_CLK,
	input ENET1_RX_COL,
	input ENET1_RX_CRS,
	input [3:0] ENET1_RX_DATA,
	input ENET1_RX_DV,
	input ENET1_RX_ER,
	input ENET1_TX_CLK,
	output [3:0] ENET1_TX_DATA,
	output ENET1_TX_EN,
	output ENET1_TX_ER,
	input ENET1_LINK100,
	input TD_CLK27,
	input [7:0] TD_DATA,
	input TD_HS,
	output TD_RESET_N,
	input TD_VS,
	inout [15:0] OTG_DATA,
	output [1:0] OTG_ADDR,
	output OTG_CS_N,
	output OTG_WR_N,
	output OTG_RD_N,
	input OTG_INT,
	output OTG_RST_N,
	input IRDA_RXD,
	output [12:0] DRAM_ADDR,
	output [1:0] DRAM_BA,
	output DRAM_CAS_N,
	output DRAM_CKE,
	output DRAM_CLK,
	output DRAM_CS_N,
	inout [31:0] DRAM_DQ,
	output [3:0] DRAM_DQM,
	output DRAM_RAS_N,
	output DRAM_WE_N,
	output [19:0] SRAM_ADDR,
	output SRAM_CE_N,
	inout [15:0] SRAM_DQ,
	output SRAM_LB_N,
	output SRAM_OE_N,
	output SRAM_UB_N,
	output SRAM_WE_N,
	output [22:0] FL_ADDR,
	output FL_CE_N,
	inout [7:0] FL_DQ,
	output FL_OE_N,
	output FL_RST_N,
	input FL_RY,
	output FL_WE_N,
	output FL_WP_N,
	inout [35:0] GPIO,
	input HSMC_CLKIN_P1,
	input HSMC_CLKIN_P2,
	input HSMC_CLKIN0,
	output HSMC_CLKOUT_P1,
	output HSMC_CLKOUT_P2,
	output HSMC_CLKOUT0,
	inout [3:0] HSMC_D,
	input [16:0] HSMC_RX_D_P,
	output [16:0] HSMC_TX_D_P,
	inout [6:0] EX_IO
);

logic rst_n;
logic clk25;
logic key1_show_map;
logic key2_solve;
logic [9:0] vga_x;
logic [9:0] vga_y;
logic vga_visible;
logic [7:0] vga_r;
logic [7:0] vga_g;
logic [7:0] vga_b;
logic [7:0] mouse_vga_r;
logic [7:0] mouse_vga_g;
logic [7:0] mouse_vga_b;
logic [9:0] mouse_x;
logic [9:0] mouse_y;
logic mouse_left_down;
logic mouse_left_click;
logic mouse_report_valid;
logic [7:0] mouse_report_buttons;
logic [7:0] mouse_report_dx;
logic [7:0] mouse_report_dy;
logic [21:0] mouse_tick_cnt;
logic [17:0] bullpen_ledr;
logic [8:0] bullpen_ledg;
logic [7:0] stepper0_gpio;
logic [7:0] stepper1_gpio;
logic stepper0_limit_stop;
logic stepper1_limit_stop;
logic mg996r_pwm;

assign rst_n = KEY[0];

always_ff @(posedge CLOCK_50 or negedge rst_n) begin
	if (!rst_n) clk25 <= 1'b0;
	else clk25 <= ~clk25;
end

Debounce #(.CNT_N(500000)) key1_debounce (
	.i_in(KEY[1]),
	.i_clk(CLOCK_50),
	.i_rst_n(rst_n),
	.o_debounced(),
	.o_neg(key1_show_map),
	.o_pos()
);

Debounce #(.CNT_N(500000)) key2_debounce (
	.i_in(KEY[2]),
	.i_clk(CLOCK_50),
	.i_rst_n(rst_n),
	.o_debounced(),
	.o_neg(key2_solve),
	.o_pos()
);

VgaSync vga_sync (
	.i_clk(clk25),
	.i_rst_n(rst_n),
	.o_x(vga_x),
	.o_y(vga_y),
	.o_visible(vga_visible),
	.o_hs(VGA_HS),
	.o_vs(VGA_VS)
);

BullpenFpgaCore bullpen_core (
	.i_clk(CLOCK_50),
	.i_rst_n(rst_n),
	.i_key_show_map(key1_show_map),
	.i_key_solve(key2_solve),
	.i_vga_x(vga_x),
	.i_vga_y(vga_y),
	.i_vga_visible(vga_visible),
	.o_vga_r(vga_r),
	.o_vga_g(vga_g),
	.o_vga_b(vga_b),
	.o_ledr(bullpen_ledr),
	.o_ledg(bullpen_ledg),
	.o_sram_addr(SRAM_ADDR),
	.io_sram_dq(SRAM_DQ),
	.o_sram_ce_n(SRAM_CE_N),
	.o_sram_lb_n(SRAM_LB_N),
	.o_sram_oe_n(SRAM_OE_N),
	.o_sram_ub_n(SRAM_UB_N),
	.o_sram_we_n(SRAM_WE_N)
);

// Temporary mouse/cursor checker inside the main DE2_115 top.
// SW[17]=1 selects this checker on VGA.
// SW[0]=left, SW[1]=right, SW[2]=up, SW[3]=down, SW[4]=left-click.
always_ff @(posedge CLOCK_50 or negedge rst_n) begin
	if (!rst_n) begin
		mouse_tick_cnt <= 22'd0;
		mouse_report_valid <= 1'b0;
		mouse_report_buttons <= 8'd0;
		mouse_report_dx <= 8'd0;
		mouse_report_dy <= 8'd0;
	end else begin
		mouse_report_valid <= 1'b0;
		mouse_tick_cnt <= mouse_tick_cnt + 22'd1;

		if (mouse_tick_cnt == 22'd0) begin
			mouse_report_valid <= 1'b1;
			mouse_report_buttons <= {7'd0, SW[4]};

			if (SW[0]) mouse_report_dx <= 8'hfc;
			else if (SW[1]) mouse_report_dx <= 8'h04;
			else mouse_report_dx <= 8'h00;

			if (SW[2]) mouse_report_dy <= 8'h04;
			else if (SW[3]) mouse_report_dy <= 8'hfc;
			else mouse_report_dy <= 8'h00;
		end
	end
end

MousePointerCore mouse_core (
	.i_clk(CLOCK_50),
	.i_rst_n(rst_n),
	.i_report_valid(mouse_report_valid),
	.i_buttons(mouse_report_buttons),
	.i_dx(mouse_report_dx),
	.i_dy(mouse_report_dy),
	.o_mouse_x(mouse_x),
	.o_mouse_y(mouse_y),
	.o_left_down(mouse_left_down),
	.o_left_click(mouse_left_click)
);

MouseVgaCheckRenderer mouse_renderer (
	.i_x(vga_x),
	.i_y(vga_y),
	.i_visible(vga_visible),
	.i_mouse_x(mouse_x),
	.i_mouse_y(mouse_y),
	.i_left_down(mouse_left_down),
	.o_r(mouse_vga_r),
	.o_g(mouse_vga_g),
	.o_b(mouse_vga_b)
);

StepperDrv8825 #(
	.HALF_PERIOD_CYCLES(2500),
	.DIR_LEVEL(1'b1),
	.MICROSTEP_MODE(3'b101)
) stepper_motor_0 (
	.i_clk(CLOCK_50),
	.i_rst_n(rst_n),
	.i_stop(stepper0_limit_stop),
	.o_step(stepper0_gpio[0]),
	.o_dir(stepper0_gpio[1]),
	.o_enable_n(stepper0_gpio[2]),
	.o_sleep_n(stepper0_gpio[3]),
	.o_reset_n(stepper0_gpio[4]),
	.o_ms1(stepper0_gpio[5]),
	.o_ms2(stepper0_gpio[6]),
	.o_ms3(stepper0_gpio[7])
);

StepperDrv8825 #(
	.HALF_PERIOD_CYCLES(2500),
	.DIR_LEVEL(1'b1),
	.MICROSTEP_MODE(3'b101)
) stepper_motor_1 (
	.i_clk(CLOCK_50),
	.i_rst_n(rst_n),
	.i_stop(stepper1_limit_stop),
	.o_step(stepper1_gpio[0]),
	.o_dir(stepper1_gpio[1]),
	.o_enable_n(stepper1_gpio[2]),
	.o_sleep_n(stepper1_gpio[3]),
	.o_reset_n(stepper1_gpio[4]),
	.o_ms1(stepper1_gpio[5]),
	.o_ms2(stepper1_gpio[6]),
	.o_ms3(stepper1_gpio[7])
);

ServoPwmMG996R #(
	.CLK_HZ(50000000),
	.PERIOD_US(20000),
	.PULSE_A_US(1000),
	.PULSE_B_US(1500),
	.RAMP_STEP_US(5)
) mg996r_servo (
	.i_clk(CLOCK_50),
	.i_rst_n(rst_n),
	.i_target_b(SW[14]),
	.o_pwm(mg996r_pwm)
);

assign VGA_CLK = clk25;
assign VGA_BLANK_N = vga_visible;
assign VGA_SYNC_N = 1'b0;
assign VGA_R = SW[17] ? mouse_vga_r : vga_r;
assign VGA_G = SW[17] ? mouse_vga_g : vga_g;
assign VGA_B = SW[17] ? mouse_vga_b : vga_b;

assign LEDG = SW[17] ? {4'd0, mouse_left_click, mouse_left_down, OTG_INT, SW[17], 1'b1} : bullpen_ledg;
assign LEDR = SW[17] ? {mouse_y[7:0], mouse_x} : {bullpen_ledr[17:15], SW[14], bullpen_ledr[13:0]};

assign HEX0 = 7'h7f;
assign HEX1 = 7'h7f;
assign HEX2 = 7'h7f;
assign HEX3 = 7'h7f;
assign HEX4 = 7'h7f;
assign HEX5 = 7'h7f;
assign HEX6 = 7'h7f;
assign HEX7 = 7'h7f;

assign LCD_BLON = 1'b0;
assign LCD_ON = 1'b0;
assign LCD_EN = 1'b0;
assign LCD_RS = 1'b0;
assign LCD_RW = 1'b1;
assign LCD_DATA = 8'hzz;

assign UART_CTS = 1'b0;
assign UART_TXD = 1'b1;
assign SD_CLK = 1'b0;
assign SD_CMD = 1'bz;
assign SD_DAT = 4'hz;
assign TD_RESET_N = 1'b0;

assign AUD_DACDAT = 1'b0;
assign AUD_XCK = 1'b0;
assign AUD_ADCLRCK = 1'bz;
assign AUD_BCLK = 1'bz;
assign AUD_DACLRCK = 1'bz;

assign EEP_I2C_SCLK = 1'b1;
assign EEP_I2C_SDAT = 1'bz;
assign I2C_SCLK = 1'b1;
assign I2C_SDAT = 1'bz;

assign ENET0_GTX_CLK = 1'b0;
assign ENET0_MDC = 1'b0;
assign ENET0_RST_N = 1'b0;
assign ENET0_TX_DATA = 4'd0;
assign ENET0_TX_EN = 1'b0;
assign ENET0_TX_ER = 1'b0;
assign ENET1_GTX_CLK = 1'b0;
assign ENET1_MDC = 1'b0;
assign ENET1_RST_N = 1'b0;
assign ENET1_TX_DATA = 4'd0;
assign ENET1_TX_EN = 1'b0;
assign ENET1_TX_ER = 1'b0;

assign DRAM_ADDR = 13'd0;
assign DRAM_BA = 2'd0;
assign DRAM_CAS_N = 1'b1;
assign DRAM_CKE = 1'b0;
assign DRAM_CLK = 1'b0;
assign DRAM_CS_N = 1'b1;
assign DRAM_DQ = 32'hzzzzzzzz;
assign DRAM_DQM = 4'hf;
assign DRAM_RAS_N = 1'b1;
assign DRAM_WE_N = 1'b1;

assign FL_ADDR = 23'd0;
assign FL_CE_N = 1'b1;
assign FL_DQ = 8'hzz;
assign FL_OE_N = 1'b1;
assign FL_RST_N = 1'b1;
assign FL_WE_N = 1'b1;
assign FL_WP_N = 1'b1;

assign OTG_DATA = 16'hzzzz;
assign OTG_ADDR = 2'd0;
assign OTG_CS_N = 1'b1;
assign OTG_WR_N = 1'b1;
assign OTG_RD_N = 1'b1;
assign OTG_RST_N = 1'b0;

assign PS2_CLK = 1'bz;
assign PS2_DAT = 1'bz;
assign PS2_CLK2 = 1'bz;
assign PS2_DAT2 = 1'bz;
assign GPIO[7:0] = stepper0_gpio;
assign GPIO[8] = 1'bz;
assign GPIO[15:9] = stepper1_gpio[7:1];
assign GPIO[16] = stepper1_gpio[0];
assign GPIO[17] = mg996r_pwm;
assign GPIO[31:18] = 14'hzzzz;
assign GPIO[35:32] = 4'hz;
assign stepper0_limit_stop = GPIO[32];
assign stepper1_limit_stop = GPIO[33];
assign HSMC_CLKOUT_P1 = 1'b0;
assign HSMC_CLKOUT_P2 = 1'b0;
assign HSMC_CLKOUT0 = 1'b0;
assign HSMC_D = 4'hz;
assign HSMC_TX_D_P = 17'd0;
assign EX_IO = 7'hz;
assign SMA_CLKOUT = 1'b0;

endmodule
