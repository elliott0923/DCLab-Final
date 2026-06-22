// --------------------------------------------------------------------
// Copyright (c) 2010 by Terasic Technologies Inc. 
// --------------------------------------------------------------------
//
// Permission:
//
//   Terasic grants permission to use and modify this code for use
//   in synthesis for all Terasic Development Boards and Altera Development 
//   Kits made by Terasic.  Other use of this code, including the selling 
//   ,duplication, or modification of any portion is strictly prohibited.
//
// Disclaimer:
//
//   This VHDL/Verilog or C/C++ source code is intended as a design reference
//   which illustrates how these types of functions can be implemented.
//   It is the user's responsibility to verify their design for
//   consistency and functionality through the use of formal
//   verification methods.  Terasic provides no warranty regarding the use 
//   or functionality of this code.
//
// --------------------------------------------------------------------
//           
//                     Terasic Technologies Inc
//                     356 Fu-Shin E. Rd Sec. 1. JhuBei City,
//                     HsinChu County, Taiwan
//                     302
//
//                     web: http://www.terasic.com/
//                     email: support@terasic.com
//
// --------------------------------------------------------------------
//
// Major Functions:	It can realize a USB Mouse, and display the position
//                  with a cross on VGA,and when you move the Mouse,the 
//                  mark will be display on the screen.
// --------------------------------------------------------------------
//
// Revision History :
// --------------------------------------------------------------------
//   Ver  :| Author            :| Mod. Date :| Changes Made:
//   V1.0 :| Peli Li           :| 03/25/2010:| Initial Revision
//   V2.0 :| Peli Li           :| 04/19/2010:| change the vga controller core,chang the parametre of the dram and flash
//   V3.0 :| Peli Li           :| 06/21/2010:| change the background picture
//   V4.0 :| Peli Li           :| 10/19/2012:| change the phy from ISP1362 to CY7C67200
// --------------------------------------------------------------------
module DE2_115_NIOS_HOST_MOUSE_VGA(

	//////// CLOCK //////////
	CLOCK_50,
   CLOCK2_50,
   CLOCK3_50,
	ENETCLK_25,

	//////// Sma //////////
	SMA_CLKIN,
	SMA_CLKOUT,

	//////// LED //////////
	LEDG,
	LEDR,

	//////// KEY //////////
	KEY,

	//////// SW //////////
	SW,

	//////// SEG7 //////////
	HEX0,
	HEX1,
	HEX2,
	HEX3,
	HEX4,
	HEX5,
	HEX6,
	HEX7,

	//////// LCD //////////
	LCD_BLON,
	LCD_DATA,
	LCD_EN,
	LCD_ON,
	LCD_RS,
	LCD_RW,

	//////// RS232 //////////
	UART_CTS,
	UART_RTS,
	UART_RXD,
	UART_TXD,

	//////// PS2 //////////
	PS2_CLK,
	PS2_DAT,
	PS2_CLK2,
	PS2_DAT2,

	//////// SDCARD //////////
	SD_CLK,
	SD_CMD,
	SD_DAT,
	SD_WP_N,

	//////// VGA //////////
	VGA_B,
	VGA_BLANK_N,
	VGA_CLK,
	VGA_G,
	VGA_HS,
	VGA_R,
	VGA_SYNC_N,
	VGA_VS,

	//////// Audio //////////
	AUD_ADCDAT,
	AUD_ADCLRCK,
	AUD_BCLK,
	AUD_DACDAT,
	AUD_DACLRCK,
	AUD_XCK,

	//////// I2C for EEPROM //////////
	EEP_I2C_SCLK,
	EEP_I2C_SDAT,

	//////// I2C for Audio and Tv-Decode //////////
	I2C_SCLK,
	I2C_SDAT,

	//////// Ethernet 0 //////////
	ENET0_GTX_CLK,
	ENET0_INT_N,
	ENET0_MDC,
	ENET0_MDIO,
	ENET0_RST_N,
	ENET0_RX_CLK,
	ENET0_RX_COL,
	ENET0_RX_CRS,
	ENET0_RX_DATA,
	ENET0_RX_DV,
	ENET0_RX_ER,
	ENET0_TX_CLK,
	ENET0_TX_DATA,
	ENET0_TX_EN,
	ENET0_TX_ER,
	ENET0_LINK100,

	//////// Ethernet 1 //////////
	ENET1_GTX_CLK,
	ENET1_INT_N,
	ENET1_MDC,
	ENET1_MDIO,
	ENET1_RST_N,
	ENET1_RX_CLK,
	ENET1_RX_COL,
	ENET1_RX_CRS,
	ENET1_RX_DATA,
	ENET1_RX_DV,
	ENET1_RX_ER,
	ENET1_TX_CLK,
	ENET1_TX_DATA,
	ENET1_TX_EN,
	ENET1_TX_ER,
	ENET1_LINK100,

	//////// TV Decoder //////////
	TD_CLK27,
	TD_DATA,
	TD_HS,
	TD_RESET_N,
	TD_VS,

   /////// USB OTG controller
   OTG_DATA,
   OTG_ADDR,
   OTG_CS_N,
   OTG_WR_N,
   OTG_RD_N,
   OTG_INT,
   OTG_RST_N,
	 
	//////// IR Receiver //////////
	IRDA_RXD,

	//////// SDRAM //////////
	DRAM_ADDR,
	DRAM_BA,
	DRAM_CAS_N,
	DRAM_CKE,
	DRAM_CLK,
	DRAM_CS_N,
	DRAM_DQ,
	DRAM_DQM,
	DRAM_RAS_N,
	DRAM_WE_N,

	//////// SRAM //////////
	SRAM_ADDR,
	SRAM_CE_N,
	SRAM_DQ,
	SRAM_LB_N,
	SRAM_OE_N,
	SRAM_UB_N,
	SRAM_WE_N,

	//////// Flash //////////
	FL_ADDR,
	FL_CE_N,
	FL_DQ,
	FL_OE_N,
	FL_RST_N,
	FL_RY,
	FL_WE_N,
	FL_WP_N,

	//////// GPIO //////////
	GPIO,

	//////// HSMC (LVDS) //////////
//	HSMC_CLKIN_N1,
//	HSMC_CLKIN_N2,
	HSMC_CLKIN_P1,
	HSMC_CLKIN_P2,
	HSMC_CLKIN0,
//	HSMC_CLKOUT_N1,
//	HSMC_CLKOUT_N2,
	HSMC_CLKOUT_P1,
	HSMC_CLKOUT_P2,
	HSMC_CLKOUT0,
	HSMC_D,
//	HSMC_RX_D_N,
	HSMC_RX_D_P,
//	HSMC_TX_D_N,
	HSMC_TX_D_P,
    //////// EXTEND IO //////////
    EX_IO	
);

//=======================================================
//  PARAMETER declarations
//=======================================================


//=======================================================
//  PORT declarations
//=======================================================

//////////// CLOCK //////////
input		          		   CLOCK_50;
input		          		   CLOCK2_50;
input		          		   CLOCK3_50;
input		          		   ENETCLK_25;

//////////// Sma //////////
input		          		   SMA_CLKIN;
output		          	   SMA_CLKOUT;

//////////// LED //////////
output		     [8:0]		LEDG;
output		    [17:0]		LEDR;

//////////// KEY //////////
input		       [3:0]		KEY;

//////////// SW //////////
input		      [17:0]		SW;

//////////// SEG7 //////////
output		     [6:0]		HEX0;
output		     [6:0]		HEX1;
output		     [6:0]		HEX2;
output		     [6:0]		HEX3;
output		     [6:0]		HEX4;
output		     [6:0]		HEX5;
output		     [6:0]		HEX6;
output		     [6:0]		HEX7;

//////////// LCD //////////
output		          		LCD_BLON;
inout		       [7:0]		LCD_DATA;
output		          		LCD_EN;
output		          		LCD_ON;
output		          		LCD_RS;
output		          		LCD_RW;

//////////// RS232 //////////
output		          		UART_CTS;
input		          	   	UART_RTS;
input		          		   UART_RXD;
output		          		UART_TXD;

//////////// PS2 //////////
inout		          		   PS2_CLK;
inout		          		   PS2_DAT;
inout		          		   PS2_CLK2;
inout		          		   PS2_DAT2;

//////////// SDCARD //////////
output		          		SD_CLK;
inout		          	    	SD_CMD;
inout		       [3:0]		SD_DAT;
input		          	   	SD_WP_N;

//////////// VGA //////////
output		     [7:0]		VGA_B;
output		          		VGA_BLANK_N;
output		          		VGA_CLK;
output		     [7:0]		VGA_G;
output		          		VGA_HS;
output		     [7:0]		VGA_R;
output		          		VGA_SYNC_N;
output		          		VGA_VS;

//////////// Audio //////////
input		          	   	AUD_ADCDAT;
inout		          		   AUD_ADCLRCK;
inout		          		   AUD_BCLK;
output		          		AUD_DACDAT;
inout		          		   AUD_DACLRCK;
output		          		AUD_XCK;

//////////// I2C for EEPROM //////////
output		          		EEP_I2C_SCLK;
inout		          	   	EEP_I2C_SDAT;

//////////// I2C for Audio and Tv-Decode //////////
output		          		I2C_SCLK;
inout		          		   I2C_SDAT;

//////////// Ethernet 0 //////////
output		          		ENET0_GTX_CLK;
input		          	   	ENET0_INT_N;
output		          		ENET0_MDC;
inout		          	   	ENET0_MDIO;
output		          	 	ENET0_RST_N;
input		          		   ENET0_RX_CLK;
input		          	    	ENET0_RX_COL;
input		             		ENET0_RX_CRS;
input		       [3:0]		ENET0_RX_DATA;
input		             		ENET0_RX_DV;
input		          		   ENET0_RX_ER;
input		          		   ENET0_TX_CLK;
output		    [3:0]		ENET0_TX_DATA;
output		          		ENET0_TX_EN;
output		          		ENET0_TX_ER;
input		          		   ENET0_LINK100;

//////////// Ethernet 1 //////////
output		          		ENET1_GTX_CLK;
input		          		   ENET1_INT_N;
output		          		ENET1_MDC;
inout		          		   ENET1_MDIO;
output		          		ENET1_RST_N;
input		          		   ENET1_RX_CLK;
input		          		   ENET1_RX_COL;
input		          		   ENET1_RX_CRS;
input		        [3:0]		ENET1_RX_DATA;
input		            		ENET1_RX_DV;
input		          	   	ENET1_RX_ER;
input		          	   	ENET1_TX_CLK;
output		     [3:0]		ENET1_TX_DATA;
output		          		ENET1_TX_EN;
output		          		ENET1_TX_ER;
input		          		   ENET1_LINK100;

//////////// TV Decoder 1 //////////
input		          	   	TD_CLK27;
input		     [7:0]		   TD_DATA;
input		          		   TD_HS;
output		          		TD_RESET_N;
input		          	    	TD_VS;


//////////// USB OTG controller //////////
inout           [15:0]     OTG_DATA;
output          [1:0]      OTG_ADDR;
output                     OTG_CS_N;
output                     OTG_WR_N;
output                     OTG_RD_N;
input            		      OTG_INT;
output                     OTG_RST_N;


//////////// IR Receiver //////////
input		          		   IRDA_RXD;

//////////// SDRAM //////////
output		    [12:0]		DRAM_ADDR;
output		    [1:0]		DRAM_BA;
output		          		DRAM_CAS_N;
output		          		DRAM_CKE;
output		          		DRAM_CLK;
output		          		DRAM_CS_N;
inout		      [31:0]		DRAM_DQ;
output		    [3:0]		DRAM_DQM;
output		          		DRAM_RAS_N;
output		          		DRAM_WE_N;

//////////// SRAM //////////
output		    [19:0]		SRAM_ADDR;
output		          		SRAM_CE_N;
inout		      [15:0]		SRAM_DQ;
output		          		SRAM_LB_N;
output		          		SRAM_OE_N;
output		          		SRAM_UB_N;
output		          		SRAM_WE_N;

//////////// Flash //////////
output		   [22:0]		FL_ADDR;
output		          		FL_CE_N;
inout		       [7:0]		FL_DQ;
output		          		FL_OE_N;
output		          		FL_RST_N;
input		          	   	FL_RY;
output		          		FL_WE_N;
output		          		FL_WP_N;

//////////// GPIO //////////
inout		      [35:0]		GPIO;

//////////// HSMC (LVDS) //////////

//input		          		HSMC_CLKIN_N1;
//input		          		HSMC_CLKIN_N2;
input		          	   	HSMC_CLKIN_P1;
input		          	   	HSMC_CLKIN_P2;
input		          		   HSMC_CLKIN0;
//output		          		HSMC_CLKOUT_N1;
//output		          		HSMC_CLKOUT_N2;
output		          		HSMC_CLKOUT_P1;
output		          		HSMC_CLKOUT_P2;
output		          		HSMC_CLKOUT0;
inout		        [3:0]		HSMC_D;
//input		    [16:0]		HSMC_RX_D_N;
input		       [16:0]		HSMC_RX_D_P;
//output		    [16:0]		HSMC_TX_D_N;
output		    [16:0]		HSMC_TX_D_P;

//////// EXTEND IO //////////
inout		       [6:0]		EX_IO;

//=======================================================
//  REG/WIRE declarations
//=======================================================
//seg
wire        HEX0P;
wire        HEX1P;
wire        HEX2P;
wire        HEX3P;
wire        HEX4P;
wire        HEX5P;
wire        HEX6P;
wire        HEX7P;
//vga
wire        clk_25;
wire  [9:0] vga_r10;
wire  [9:0] vga_g10;
wire  [9:0] vga_b10;
wire        sopc_vga_blank;
wire        sopc_vga_hs;
wire        sopc_vga_sync;
wire        sopc_vga_vs;
wire        bullpen_visible;
wire        bullpen_hs;
wire        bullpen_vs;
wire  [9:0] bullpen_x;
wire  [9:0] bullpen_y;
wire  [7:0] bullpen_r;
wire  [7:0] bullpen_g;
wire  [7:0] bullpen_b;
wire [17:0] nios_ledr;
wire  [8:0] nios_ledg;
wire [17:0] bullpen_ledr;
wire  [8:0] bullpen_ledg;
wire [99:0] bullpen_solution_board;
wire        bullpen_solution_valid;
wire [139:0] bullpen_route_cells;
wire [4:0]  bullpen_route_len;
wire        bullpen_route_ready;
wire  [7:0] stepper0_gpio;
wire  [7:0] stepper1_gpio;
wire        stepper0_limit_stop;
wire        stepper1_limit_stop;
wire        stepper0_limit_high;
wire        stepper1_limit_high;
wire        key1_pressed;
wire        key3_pressed;
wire        stepper0_run;
wire        stepper1_run;
wire        stepper0_stop_cmd;
wire        stepper1_stop_cmd;
wire        stepper0_dir_level;
wire        stepper1_dir_level;
wire        mg996r_pwm;
wire        mg996r_target_b;

wire        reset_n; //reset
reg  [2:0] key1_sync;
reg  [2:0] key3_sync;
reg  [1:0] stepper0_limit_sync;
reg  [1:0] stepper1_limit_sync;
reg        stepper_homing_active;
reg        stepper0_homed;
reg        stepper1_homed;
reg        stepper0_jog_active;
reg        stepper1_jog_active;
reg [25:0] stepper0_jog_cnt;
reg [25:0] stepper1_jog_cnt;
reg [3:0]  stepper_square_state;
reg [28:0] stepper_square_cnt;
reg        bullpen_solution_request;
reg [4:0]  solution_path_state;
reg [4:0]  solution_after_dwell_state;
reg [28:0] solution_path_cnt;
reg [28:0] solution_move_cycles;
reg [3:0]  solution_current_x;
reg [3:0]  solution_current_y;
reg [3:0]  solution_target_x;
reg [3:0]  solution_target_y;
reg [3:0]  solution_scan_x;
reg [3:0]  solution_scan_y;
reg        solution_scan_finished;
reg        solution_path_returning;
reg [28:0] solution_move_x_cycles;
reg [28:0] solution_move_y_cycles;
reg [99:0] solution_remaining_board;
reg [28:0] solution_best_cost;
reg        solution_path_use_route;
reg        solution_target_tap;
reg [4:0]  solution_route_idx;
wire [6:0] solution_scan_cell_idx;
wire [6:0] solution_target_cell_idx;
wire [8:0] solution_scan_next_value;
wire [28:0] solution_scan_x_cycles;
wire [28:0] solution_scan_y_cycles;
wire [28:0] solution_scan_cost;
wire [6:0] solution_route_cell_idx;

localparam integer STEPPER0_JOG_CYCLES = 25500000; // 2 Y cells * 0.255s/cell
localparam integer STEPPER1_JOG_CYCLES = 50000000; // 1.0s at 50MHz
localparam integer STEPPER_SQUARE_X_CYCLES = 112500000; // 9 cells * 0.25s/cell
localparam integer STEPPER_SQUARE_Y_CYCLES = 114750000; // 9 cells * 0.255s/cell
localparam integer STEPPER_SQUARE_DWELL_CYCLES = 25000000; // 0.5s at each vertex
localparam integer STEPPER_SOLUTION_SERVO_HIGH_CYCLES = 25000000; // 0.5s press/down
localparam integer STEPPER_SOLUTION_SERVO_LOW_CYCLES  = 25000000; // 0.5s release/up
localparam integer STEPPER_SOLUTION_TAP_CYCLES =
    STEPPER_SOLUTION_SERVO_HIGH_CYCLES + STEPPER_SOLUTION_SERVO_LOW_CYCLES;

localparam [3:0] STEPPER_SQ_IDLE       = 4'd0;
localparam [3:0] STEPPER_SQ_UP         = 4'd1;
localparam [3:0] STEPPER_SQ_WAIT_1_10  = 4'd2;
localparam [3:0] STEPPER_SQ_RIGHT      = 4'd3;
localparam [3:0] STEPPER_SQ_WAIT_10_10 = 4'd4;
localparam [3:0] STEPPER_SQ_DOWN       = 4'd5;
localparam [3:0] STEPPER_SQ_WAIT_10_1  = 4'd6;
localparam [3:0] STEPPER_SQ_LEFT       = 4'd7;
localparam [3:0] STEPPER_SQ_WAIT_1_1   = 4'd8;

localparam [4:0] SOL_PATH_IDLE          = 5'd0;
localparam [4:0] SOL_PATH_WAIT_SOLUTION = 5'd1;
localparam [4:0] SOL_PATH_FIND          = 5'd2;
localparam [4:0] SOL_PATH_SELECT        = 5'd3;
localparam [4:0] SOL_PATH_DWELL         = 5'd5;
localparam [4:0] SOL_PATH_MOVE_BOTH     = 5'd6;
localparam [4:0] SOL_PATH_ROUTE_SELECT  = 5'd7;
localparam [28:0] SOL_PATH_INF_COST     = 29'h1fffffff;

function [6:0] solution_coord_to_cell_idx;
    input [3:0] x;
    input [3:0] y;
    begin
        solution_coord_to_cell_idx = ((4'd10 - y) * 7'd10) + (x - 4'd1);
    end
endfunction

function [8:0] solution_next_scan;
    input [3:0] x;
    input [3:0] y;
    begin
        if (y[0]) begin
            if (x < 4'd10)
                solution_next_scan = {1'b0, x + 4'd1, y};
            else if (y < 4'd10)
                solution_next_scan = {1'b0, 4'd10, y + 4'd1};
            else
                solution_next_scan = {1'b1, x, y};
        end else begin
            if (x > 4'd1)
                solution_next_scan = {1'b0, x - 4'd1, y};
            else if (y < 4'd10)
                solution_next_scan = {1'b0, 4'd1, y + 4'd1};
            else
                solution_next_scan = {1'b1, x, y};
        end
    end
endfunction

function [28:0] solution_delta_cycles;
    input [3:0] from_pos;
    input [3:0] to_pos;
    reg [3:0] delta;
    begin
        delta = (to_pos >= from_pos) ? (to_pos - from_pos) : (from_pos - to_pos);
        case (delta)
            4'd0: solution_delta_cycles = 29'd0;
            4'd1: solution_delta_cycles = 29'd12500000;
            4'd2: solution_delta_cycles = 29'd25000000;
            4'd3: solution_delta_cycles = 29'd37500000;
            4'd4: solution_delta_cycles = 29'd50000000;
            4'd5: solution_delta_cycles = 29'd62500000;
            4'd6: solution_delta_cycles = 29'd75000000;
            4'd7: solution_delta_cycles = 29'd87500000;
            4'd8: solution_delta_cycles = 29'd100000000;
            default: solution_delta_cycles = 29'd112500000;
        endcase
    end
endfunction

function [28:0] solution_delta_y_cycles;
    input [3:0] from_pos;
    input [3:0] to_pos;
    reg [3:0] delta;
    begin
        delta = (to_pos >= from_pos) ? (to_pos - from_pos) : (from_pos - to_pos);
        case (delta)
            4'd0: solution_delta_y_cycles = 29'd0;
            4'd1: solution_delta_y_cycles = 29'd12750000;
            4'd2: solution_delta_y_cycles = 29'd25500000;
            4'd3: solution_delta_y_cycles = 29'd38250000;
            4'd4: solution_delta_y_cycles = 29'd51000000;
            4'd5: solution_delta_y_cycles = 29'd63750000;
            4'd6: solution_delta_y_cycles = 29'd76500000;
            4'd7: solution_delta_y_cycles = 29'd89250000;
            4'd8: solution_delta_y_cycles = 29'd102000000;
            default: solution_delta_y_cycles = 29'd114750000;
        endcase
    end
endfunction

function [28:0] solution_max_cycles;
    input [28:0] x_cycles;
    input [28:0] y_cycles;
    begin
        solution_max_cycles = (x_cycles >= y_cycles) ? x_cycles : y_cycles;
    end
endfunction

function [3:0] solution_idx_to_x;
    input [6:0] idx;
    reg [6:0] col;
    begin
        if (idx < 7'd10)
            col = idx;
        else if (idx < 7'd20)
            col = idx - 7'd10;
        else if (idx < 7'd30)
            col = idx - 7'd20;
        else if (idx < 7'd40)
            col = idx - 7'd30;
        else if (idx < 7'd50)
            col = idx - 7'd40;
        else if (idx < 7'd60)
            col = idx - 7'd50;
        else if (idx < 7'd70)
            col = idx - 7'd60;
        else if (idx < 7'd80)
            col = idx - 7'd70;
        else if (idx < 7'd90)
            col = idx - 7'd80;
        else
            col = idx - 7'd90;
        solution_idx_to_x = col[3:0] + 4'd1;
    end
endfunction

function [3:0] solution_idx_to_y;
    input [6:0] idx;
    begin
        if (idx < 7'd10)
            solution_idx_to_y = 4'd10;
        else if (idx < 7'd20)
            solution_idx_to_y = 4'd9;
        else if (idx < 7'd30)
            solution_idx_to_y = 4'd8;
        else if (idx < 7'd40)
            solution_idx_to_y = 4'd7;
        else if (idx < 7'd50)
            solution_idx_to_y = 4'd6;
        else if (idx < 7'd60)
            solution_idx_to_y = 4'd5;
        else if (idx < 7'd70)
            solution_idx_to_y = 4'd4;
        else if (idx < 7'd80)
            solution_idx_to_y = 4'd3;
        else if (idx < 7'd90)
            solution_idx_to_y = 4'd2;
        else
            solution_idx_to_y = 4'd1;
    end
endfunction

//=======================================================
//  ARITECTURE declarations
//=======================================================

assign reset_n = KEY[0];
assign VGA_CLK = clk_25;
assign VGA_HS = bullpen_hs;
assign VGA_VS = bullpen_vs;
assign VGA_BLANK_N = bullpen_visible;
assign VGA_SYNC_N = 1'b0;
assign VGA_R = bullpen_r;
assign VGA_G = bullpen_g;
assign VGA_B = bullpen_b;
assign LEDR = {bullpen_ledr[17:15], mg996r_target_b, bullpen_ledr[13:0]};
assign LEDG = bullpen_ledg;
assign key1_pressed = (key1_sync[2:1] == 2'b10);
assign key3_pressed = (key3_sync[2:1] == 2'b10);
assign stepper0_limit_high = stepper0_limit_sync[1];
assign stepper1_limit_high = stepper1_limit_sync[1];
assign solution_scan_cell_idx = solution_coord_to_cell_idx(solution_scan_x, solution_scan_y);
assign solution_target_cell_idx = solution_coord_to_cell_idx(solution_target_x, solution_target_y);
assign solution_scan_next_value = solution_next_scan(solution_scan_x, solution_scan_y);
assign solution_scan_x_cycles = solution_delta_cycles(solution_current_x, solution_scan_x);
assign solution_scan_y_cycles = solution_delta_y_cycles(solution_current_y, solution_scan_y);
assign solution_scan_cost = solution_max_cycles(solution_scan_x_cycles, solution_scan_y_cycles);
assign solution_route_cell_idx = bullpen_route_cells[solution_route_idx * 7 +: 7];
assign stepper0_run = (stepper_homing_active && !stepper0_homed) ||
                      stepper0_jog_active ||
                      (stepper_square_state == STEPPER_SQ_UP) ||
                      (stepper_square_state == STEPPER_SQ_DOWN) ||
                      ((solution_path_state == SOL_PATH_MOVE_BOTH) &&
                       (solution_path_cnt < solution_move_y_cycles));
assign stepper1_run = (stepper_homing_active && !stepper1_homed) ||
                      stepper1_jog_active ||
                      (stepper_square_state == STEPPER_SQ_RIGHT) ||
                      (stepper_square_state == STEPPER_SQ_LEFT) ||
                      ((solution_path_state == SOL_PATH_MOVE_BOTH) &&
                       (solution_path_cnt < solution_move_x_cycles));
assign stepper0_stop_cmd = !stepper0_run || ((stepper_homing_active && !stepper0_homed) && stepper0_limit_high);
assign stepper1_stop_cmd = !stepper1_run || ((stepper_homing_active && !stepper1_homed) && stepper1_limit_high);
assign stepper0_dir_level = (stepper0_jog_active ||
                             (stepper_square_state == STEPPER_SQ_UP) ||
                             ((solution_path_state == SOL_PATH_MOVE_BOTH) &&
                              (solution_target_y > solution_current_y))) ? 1'b0 : 1'b1;
assign stepper1_dir_level = (stepper1_jog_active ||
                             (stepper_square_state == STEPPER_SQ_RIGHT) ||
                             ((solution_path_state == SOL_PATH_MOVE_BOTH) &&
                              (solution_target_x > solution_current_x))) ? 1'b0 : 1'b1;
assign mg996r_target_b = (solution_path_state == SOL_PATH_DWELL) ?
                         (solution_path_cnt < STEPPER_SOLUTION_SERVO_HIGH_CYCLES) :
                         SW[14];

always @(posedge CLOCK_50 or negedge reset_n) begin
    if (!reset_n) begin
        key1_sync <= 3'b111;
        key3_sync <= 3'b111;
        stepper0_limit_sync <= 2'b00;
        stepper1_limit_sync <= 2'b00;
        stepper_homing_active <= 1'b0;
        stepper0_homed <= 1'b0;
        stepper1_homed <= 1'b0;
        stepper0_jog_active <= 1'b0;
        stepper1_jog_active <= 1'b0;
        stepper0_jog_cnt <= 26'd0;
        stepper1_jog_cnt <= 26'd0;
        stepper_square_state <= STEPPER_SQ_IDLE;
        stepper_square_cnt <= 29'd0;
        bullpen_solution_request <= 1'b0;
        solution_path_state <= SOL_PATH_IDLE;
        solution_after_dwell_state <= SOL_PATH_IDLE;
        solution_path_cnt <= 29'd0;
        solution_move_cycles <= 29'd0;
        solution_current_x <= 4'd1;
        solution_current_y <= 4'd1;
        solution_target_x <= 4'd1;
        solution_target_y <= 4'd1;
        solution_scan_x <= 4'd1;
        solution_scan_y <= 4'd1;
        solution_scan_finished <= 1'b0;
        solution_path_returning <= 1'b0;
        solution_move_x_cycles <= 29'd0;
        solution_move_y_cycles <= 29'd0;
        solution_remaining_board <= 100'd0;
        solution_best_cost <= SOL_PATH_INF_COST;
        solution_path_use_route <= 1'b0;
        solution_target_tap <= 1'b0;
        solution_route_idx <= 5'd0;
    end else begin
        bullpen_solution_request <= 1'b0;
        key1_sync <= {key1_sync[1:0], KEY[1]};
        key3_sync <= {key3_sync[1:0], KEY[3]};
        stepper0_limit_sync <= {stepper0_limit_sync[0], stepper0_limit_stop};
        stepper1_limit_sync <= {stepper1_limit_sync[0], stepper1_limit_stop};

        if (key1_pressed) begin
            stepper_homing_active <= 1'b1;
            stepper0_homed <= 1'b0;
            stepper1_homed <= 1'b0;
            stepper0_jog_active <= 1'b0;
            stepper1_jog_active <= 1'b0;
            stepper0_jog_cnt <= 26'd0;
            stepper1_jog_cnt <= 26'd0;
            stepper_square_state <= STEPPER_SQ_IDLE;
            stepper_square_cnt <= 29'd0;
            solution_path_state <= SOL_PATH_IDLE;
            solution_after_dwell_state <= SOL_PATH_IDLE;
            solution_path_cnt <= 29'd0;
            solution_move_cycles <= 29'd0;
            solution_current_x <= 4'd1;
            solution_current_y <= 4'd1;
            solution_target_x <= 4'd1;
            solution_target_y <= 4'd1;
            solution_scan_x <= 4'd1;
            solution_scan_y <= 4'd1;
            solution_scan_finished <= 1'b0;
            solution_path_returning <= 1'b0;
            solution_move_x_cycles <= 29'd0;
            solution_move_y_cycles <= 29'd0;
            solution_remaining_board <= 100'd0;
            solution_best_cost <= SOL_PATH_INF_COST;
            solution_path_use_route <= 1'b0;
            solution_target_tap <= 1'b0;
            solution_route_idx <= 5'd0;
        end else if (stepper_homing_active) begin
            if (stepper0_limit_high) stepper0_homed <= 1'b1;
            if (stepper1_limit_high) stepper1_homed <= 1'b1;

            if ((stepper0_homed || stepper0_limit_high) &&
                (stepper1_homed || stepper1_limit_high)) begin
                stepper_homing_active <= 1'b0;
            end
        end else if (key3_pressed) begin
            stepper0_jog_cnt <= 26'd0;
            stepper1_jog_cnt <= 26'd0;
            stepper_square_cnt <= 29'd0;
            solution_after_dwell_state <= SOL_PATH_IDLE;
            solution_path_cnt <= 29'd0;
            solution_move_cycles <= 29'd0;
            solution_current_x <= 4'd1;
            solution_current_y <= 4'd1;
            solution_target_x <= 4'd1;
            solution_target_y <= 4'd1;
            solution_scan_x <= 4'd1;
            solution_scan_y <= 4'd1;
            solution_scan_finished <= 1'b0;
            solution_path_returning <= 1'b0;
            solution_move_x_cycles <= 29'd0;
            solution_move_y_cycles <= 29'd0;
            solution_remaining_board <= 100'd0;
            solution_best_cost <= SOL_PATH_INF_COST;
            solution_path_use_route <= SW[7] && bullpen_route_ready;
            solution_target_tap <= 1'b0;
            solution_route_idx <= 5'd0;

            if (SW[12]) begin
                stepper0_jog_active <= 1'b0;
                stepper1_jog_active <= 1'b0;
                stepper_square_state <= STEPPER_SQ_IDLE;
                if (bullpen_solution_valid) begin
                    solution_remaining_board <= bullpen_solution_board;
                    solution_path_state <= (SW[7] && bullpen_route_ready) ? SOL_PATH_ROUTE_SELECT : SOL_PATH_FIND;
                end else begin
                    bullpen_solution_request <= 1'b1;
                    solution_path_state <= SOL_PATH_WAIT_SOLUTION;
                end
            end else if (SW[13]) begin
                stepper0_jog_active <= 1'b0;
                stepper1_jog_active <= 1'b0;
                stepper_square_state <= STEPPER_SQ_UP;
                solution_path_state <= SOL_PATH_IDLE;
            end else begin
                stepper0_jog_active <= 1'b1;
                stepper1_jog_active <= 1'b1;
                stepper_square_state <= STEPPER_SQ_IDLE;
                solution_path_state <= SOL_PATH_IDLE;
            end
        end else begin
            case (stepper_square_state)
                STEPPER_SQ_IDLE: begin
                    stepper_square_cnt <= 29'd0;
                end

                STEPPER_SQ_UP: begin
                    if (stepper_square_cnt == STEPPER_SQUARE_Y_CYCLES - 1) begin
                        stepper_square_state <= STEPPER_SQ_WAIT_1_10;
                        stepper_square_cnt <= 29'd0;
                    end else begin
                        stepper_square_cnt <= stepper_square_cnt + 29'd1;
                    end
                end

                STEPPER_SQ_WAIT_1_10: begin
                    if (stepper_square_cnt == STEPPER_SQUARE_DWELL_CYCLES - 1) begin
                        stepper_square_state <= STEPPER_SQ_RIGHT;
                        stepper_square_cnt <= 29'd0;
                    end else begin
                        stepper_square_cnt <= stepper_square_cnt + 29'd1;
                    end
                end

                STEPPER_SQ_RIGHT: begin
                    if (stepper_square_cnt == STEPPER_SQUARE_X_CYCLES - 1) begin
                        stepper_square_state <= STEPPER_SQ_WAIT_10_10;
                        stepper_square_cnt <= 29'd0;
                    end else begin
                        stepper_square_cnt <= stepper_square_cnt + 29'd1;
                    end
                end

                STEPPER_SQ_WAIT_10_10: begin
                    if (stepper_square_cnt == STEPPER_SQUARE_DWELL_CYCLES - 1) begin
                        stepper_square_state <= STEPPER_SQ_DOWN;
                        stepper_square_cnt <= 29'd0;
                    end else begin
                        stepper_square_cnt <= stepper_square_cnt + 29'd1;
                    end
                end

                STEPPER_SQ_DOWN: begin
                    if (stepper_square_cnt == STEPPER_SQUARE_Y_CYCLES - 1) begin
                        stepper_square_state <= STEPPER_SQ_WAIT_10_1;
                        stepper_square_cnt <= 29'd0;
                    end else begin
                        stepper_square_cnt <= stepper_square_cnt + 29'd1;
                    end
                end

                STEPPER_SQ_WAIT_10_1: begin
                    if (stepper_square_cnt == STEPPER_SQUARE_DWELL_CYCLES - 1) begin
                        stepper_square_state <= STEPPER_SQ_LEFT;
                        stepper_square_cnt <= 29'd0;
                    end else begin
                        stepper_square_cnt <= stepper_square_cnt + 29'd1;
                    end
                end

                STEPPER_SQ_LEFT: begin
                    if (stepper_square_cnt == STEPPER_SQUARE_X_CYCLES - 1) begin
                        stepper_square_state <= STEPPER_SQ_WAIT_1_1;
                        stepper_square_cnt <= 29'd0;
                    end else begin
                        stepper_square_cnt <= stepper_square_cnt + 29'd1;
                    end
                end

                STEPPER_SQ_WAIT_1_1: begin
                    if (stepper_square_cnt == STEPPER_SQUARE_DWELL_CYCLES - 1) begin
                        stepper_square_state <= STEPPER_SQ_IDLE;
                        stepper_square_cnt <= 29'd0;
                    end else begin
                        stepper_square_cnt <= stepper_square_cnt + 29'd1;
                    end
                end

                default: begin
                    stepper_square_state <= STEPPER_SQ_IDLE;
                    stepper_square_cnt <= 29'd0;
                end
            endcase

            case (solution_path_state)
                SOL_PATH_IDLE: begin
                    solution_path_cnt <= 29'd0;
                    solution_move_cycles <= 29'd0;
                    solution_move_x_cycles <= 29'd0;
                    solution_move_y_cycles <= 29'd0;
                end

                SOL_PATH_WAIT_SOLUTION: begin
                    solution_path_cnt <= 29'd0;
                    solution_move_cycles <= 29'd0;
                    solution_move_x_cycles <= 29'd0;
                    solution_move_y_cycles <= 29'd0;
                    if (bullpen_solution_valid) begin
                        solution_remaining_board <= bullpen_solution_board;
                        solution_scan_x <= 4'd1;
                        solution_scan_y <= 4'd1;
                        solution_scan_finished <= 1'b0;
                        solution_best_cost <= SOL_PATH_INF_COST;
                        solution_path_state <= solution_path_use_route ? SOL_PATH_ROUTE_SELECT : SOL_PATH_FIND;
                    end
                end

                SOL_PATH_FIND: begin
                    solution_path_cnt <= 29'd0;
                    if (solution_remaining_board == 100'd0) begin
                        solution_target_x <= 4'd1;
                        solution_target_y <= 4'd1;
                        solution_move_x_cycles <= solution_delta_cycles(solution_current_x, 4'd1);
                        solution_move_y_cycles <= solution_delta_y_cycles(solution_current_y, 4'd1);
                        solution_move_cycles <= solution_max_cycles(
                            solution_delta_cycles(solution_current_x, 4'd1),
                            solution_delta_y_cycles(solution_current_y, 4'd1));
                        solution_path_returning <= 1'b1;
                        solution_target_tap <= 1'b0;
                        solution_path_state <= SOL_PATH_MOVE_BOTH;
                    end else begin
                        if (solution_remaining_board[solution_scan_cell_idx]) begin
                            solution_target_x <= solution_scan_x;
                            solution_target_y <= solution_scan_y;
                            solution_move_x_cycles <= solution_scan_x_cycles;
                            solution_move_y_cycles <= solution_scan_y_cycles;
                            solution_move_cycles <= solution_scan_cost;
                            solution_best_cost <= 29'd0;
                            solution_path_state <= SOL_PATH_SELECT;
                        end else if (solution_scan_next_value[8]) begin
                            solution_target_x <= 4'd1;
                            solution_target_y <= 4'd1;
                            solution_move_x_cycles <= solution_delta_cycles(solution_current_x, 4'd1);
                            solution_move_y_cycles <= solution_delta_y_cycles(solution_current_y, 4'd1);
                            solution_move_cycles <= solution_max_cycles(
                                solution_delta_cycles(solution_current_x, 4'd1),
                                solution_delta_y_cycles(solution_current_y, 4'd1));
                            solution_path_returning <= 1'b1;
                            solution_target_tap <= 1'b0;
                            solution_path_state <= SOL_PATH_MOVE_BOTH;
                        end else begin
                            solution_scan_x <= solution_scan_next_value[7:4];
                            solution_scan_y <= solution_scan_next_value[3:0];
                        end
                    end
                end

                SOL_PATH_SELECT: begin
                    solution_path_cnt <= 29'd0;
                    solution_scan_finished <= 1'b0;
                    if (solution_best_cost == SOL_PATH_INF_COST) begin
                        solution_target_x <= 4'd1;
                        solution_target_y <= 4'd1;
                        solution_move_x_cycles <= solution_delta_cycles(solution_current_x, 4'd1);
                        solution_move_y_cycles <= solution_delta_y_cycles(solution_current_y, 4'd1);
                        solution_move_cycles <= solution_max_cycles(
                            solution_delta_cycles(solution_current_x, 4'd1),
                            solution_delta_y_cycles(solution_current_y, 4'd1));
                        solution_path_returning <= 1'b1;
                        solution_path_state <= SOL_PATH_MOVE_BOTH;
                    end else begin
                        solution_remaining_board[solution_target_cell_idx] <= 1'b0;
                        solution_path_returning <= 1'b0;
                        solution_target_tap <= 1'b1;
                        solution_after_dwell_state <= SOL_PATH_FIND;
                        solution_path_state <= SOL_PATH_MOVE_BOTH;
                    end
                end

                SOL_PATH_ROUTE_SELECT: begin
                    solution_path_cnt <= 29'd0;
                    if (!bullpen_route_ready || (solution_route_idx >= bullpen_route_len)) begin
                        solution_target_x <= 4'd1;
                        solution_target_y <= 4'd1;
                        solution_move_x_cycles <= solution_delta_cycles(solution_current_x, 4'd1);
                        solution_move_y_cycles <= solution_delta_y_cycles(solution_current_y, 4'd1);
                        solution_move_cycles <= solution_max_cycles(
                            solution_delta_cycles(solution_current_x, 4'd1),
                            solution_delta_y_cycles(solution_current_y, 4'd1));
                        solution_path_returning <= 1'b1;
                        solution_target_tap <= 1'b0;
                        solution_path_state <= SOL_PATH_MOVE_BOTH;
                    end else begin
                        solution_target_x <= solution_idx_to_x(solution_route_cell_idx);
                        solution_target_y <= solution_idx_to_y(solution_route_cell_idx);
                        solution_move_x_cycles <= solution_delta_cycles(solution_current_x, solution_idx_to_x(solution_route_cell_idx));
                        solution_move_y_cycles <= solution_delta_y_cycles(solution_current_y, solution_idx_to_y(solution_route_cell_idx));
                        solution_move_cycles <= solution_max_cycles(
                            solution_delta_cycles(solution_current_x, solution_idx_to_x(solution_route_cell_idx)),
                            solution_delta_y_cycles(solution_current_y, solution_idx_to_y(solution_route_cell_idx)));
                        solution_route_idx <= solution_route_idx + 5'd1;
                        solution_path_returning <= 1'b0;
                        solution_target_tap <= 1'b1;
                        solution_after_dwell_state <= SOL_PATH_ROUTE_SELECT;
                        solution_path_state <= SOL_PATH_MOVE_BOTH;
                    end
                end

                SOL_PATH_MOVE_BOTH: begin
                    if (solution_move_cycles == 29'd0) begin
                        solution_current_x <= solution_target_x;
                        solution_current_y <= solution_target_y;
                        solution_path_cnt <= 29'd0;
                        if (solution_path_returning)
                            solution_path_state <= SOL_PATH_IDLE;
                        else if (solution_target_tap)
                            solution_path_state <= SOL_PATH_DWELL;
                        else
                            solution_path_state <= solution_after_dwell_state;
                    end else if (solution_path_cnt == solution_move_cycles - 29'd1) begin
                        solution_current_x <= solution_target_x;
                        solution_current_y <= solution_target_y;
                        solution_path_cnt <= 29'd0;
                        if (solution_path_returning)
                            solution_path_state <= SOL_PATH_IDLE;
                        else if (solution_target_tap)
                            solution_path_state <= SOL_PATH_DWELL;
                        else
                            solution_path_state <= solution_after_dwell_state;
                    end else begin
                        solution_path_cnt <= solution_path_cnt + 29'd1;
                    end
                end

                SOL_PATH_DWELL: begin
                    if (solution_path_cnt == STEPPER_SOLUTION_TAP_CYCLES - 1) begin
                        solution_path_cnt <= 29'd0;
                        if (solution_after_dwell_state == SOL_PATH_FIND) begin
                            solution_scan_x <= 4'd1;
                            solution_scan_y <= 4'd1;
                            solution_scan_finished <= 1'b0;
                            solution_best_cost <= SOL_PATH_INF_COST;
                        end
                        solution_target_tap <= 1'b0;
                        solution_path_state <= solution_after_dwell_state;
                    end else begin
                        solution_path_cnt <= solution_path_cnt + 29'd1;
                    end
                end

                default: begin
                    solution_path_state <= SOL_PATH_IDLE;
                    solution_path_cnt <= 29'd0;
                    solution_move_cycles <= 29'd0;
                    solution_move_x_cycles <= 29'd0;
                    solution_move_y_cycles <= 29'd0;
                end
            endcase

            if (stepper0_jog_active) begin
                if (stepper0_jog_cnt == STEPPER0_JOG_CYCLES - 1) begin
                    stepper0_jog_active <= 1'b0;
                    stepper0_jog_cnt <= 26'd0;
                end else begin
                    stepper0_jog_cnt <= stepper0_jog_cnt + 26'd1;
                end
            end

            if (stepper1_jog_active) begin
                if (stepper1_jog_cnt == STEPPER1_JOG_CYCLES - 1) begin
                    stepper1_jog_active <= 1'b0;
                    stepper1_jog_cnt <= 26'd0;
                end else begin
                    stepper1_jog_cnt <= stepper1_jog_cnt + 26'd1;
                end
            end
        end
    end
end

DE2_115_SOPC DE2_115_SOPC_inst(
                      // 1) global signals:
                       .clk_50(CLOCK_50),
                       .reset_n(reset_n),
                       .altpll_25(clk_25),
                       .altpll_io(),
                       .altpll_sdram(DRAM_CLK),
                       .altpll_sys(),                       
                      
                      // the_key
                       .in_port_to_the_key(KEY),

                      // the_lcd
                       .LCD_E_from_the_lcd(LCD_EN),
                       .LCD_RS_from_the_lcd(LCD_RS),
                       .LCD_RW_from_the_lcd(LCD_RW),
                       .LCD_data_to_and_from_the_lcd(LCD_DATA),

                      // the_ledg
                       .out_port_from_the_ledg(nios_ledg),

                      // the_ledr
                       .out_port_from_the_ledr(nios_ledr),
                        
                      // the_sdram
                       .zs_addr_from_the_sdram(DRAM_ADDR),
                       .zs_ba_from_the_sdram(DRAM_BA),
                       .zs_cas_n_from_the_sdram(DRAM_CAS_N),
                       .zs_cke_from_the_sdram(DRAM_CKE),
                       .zs_cs_n_from_the_sdram(DRAM_CS_N),
                       .zs_dq_to_and_from_the_sdram(DRAM_DQ),
                       .zs_dqm_from_the_sdram(DRAM_DQM),
                       .zs_ras_n_from_the_sdram(DRAM_RAS_N),
                       .zs_we_n_from_the_sdram(DRAM_WE_N),
                       
                      // the_seg7
                       .SEG7_from_the_seg7({
                              HEX7P, HEX7, HEX6P, HEX6,
                              HEX5P, HEX5, HEX4P, HEX4, 
                              HEX3P, HEX3, HEX2P, HEX2,
                              HEX1P, HEX1, HEX0P, HEX0}),

                      // the_sma_in
                       .in_port_to_the_sma_in(SMA_CLKIN),

                      // the_sma_out
                       .out_port_from_the_sma_out(SMA_CLKOUT),

                      // the_sram
                       .SRAM_ADDR_from_the_sram(SRAM_ADDR),
                       .SRAM_CE_n_from_the_sram(SRAM_CE_N),
                       .SRAM_DQ_to_and_from_the_sram(SRAM_DQ),
                       .SRAM_LB_n_from_the_sram(SRAM_LB_N),
                       .SRAM_OE_n_from_the_sram(SRAM_OE_N),
                       .SRAM_UB_n_from_the_sram(SRAM_UB_N),
                       .SRAM_WE_n_from_the_sram(SRAM_WE_N),
                       
                      // the_sw
                       .in_port_to_the_sw(SW),
                       
                      // the_usb
							  .usb_conduit_end_DATA(OTG_DATA),       // usb_conduit_end.DATA
							  .usb_conduit_end_ADDR(OTG_ADDR),       // .ADDR
							  .usb_conduit_end_RD_N(OTG_RD_N),       // .RD_N
							  .usb_conduit_end_WR_N(OTG_WR_N),       // .WR_N
							  .usb_conduit_end_CS_N(OTG_CS_N),       // .CS_N
							  .usb_conduit_end_RST_N(OTG_RST_N),     // .RST_N
							  .usb_conduit_end_INT(OTG_INT),         // .INT      			
                      //VGA
					        .avs_s1_export_VGA_BLANK_from_the_vpg(sopc_vga_blank),
					        .avs_s1_export_VGA_B_from_the_vpg(vga_b10),
					        .avs_s1_export_VGA_CLK_from_the_vpg(),
					        .avs_s1_export_VGA_G_from_the_vpg(vga_g10),
					        .avs_s1_export_VGA_HS_from_the_vpg(sopc_vga_hs),
					        .avs_s1_export_VGA_R_from_the_vpg(vga_r10),
					        .avs_s1_export_VGA_SYNC_from_the_vpg(sopc_vga_sync),
					        .avs_s1_export_VGA_VS_from_the_vpg(sopc_vga_vs),
					        .avs_s1_export_iCLK_25_to_the_vpg(clk_25)
                    );                    

VgaSync bullpen_vga_sync (
    .i_clk(clk_25),
    .i_rst_n(reset_n),
    .o_x(bullpen_x),
    .o_y(bullpen_y),
    .o_visible(bullpen_visible),
    .o_hs(bullpen_hs),
    .o_vs(bullpen_vs)
);

BullpenUsbMouseCore bullpen_usb_mouse_core (
    .i_clk(CLOCK_50),
    .i_rst_n(reset_n),
    .i_solve_key_n(KEY[2]),
    .i_vga_x(bullpen_x),
    .i_vga_y(bullpen_y),
    .i_vga_visible(bullpen_visible),
    .i_mouse_x(nios_ledr[9:0]),
    .i_mouse_y(nios_ledg[8:0]),
    .i_mouse_left(nios_ledr[10]),
    .i_mouse_right(nios_ledr[11]),
    .i_host_ledr(nios_ledr),
    .i_host_ledg(nios_ledg),
    .i_host_mode(SW[17]),
    .i_use_host_map(SW[16]),
    .i_mus_mode(SW[15]),
    .i_motor_solution_request(bullpen_solution_request),
    .o_vga_r(bullpen_r),
    .o_vga_g(bullpen_g),
    .o_vga_b(bullpen_b),
    .o_ledr(bullpen_ledr),
    .o_ledg(bullpen_ledg),
    .o_solution_board(bullpen_solution_board),
    .o_solution_valid(bullpen_solution_valid),
    .o_route_cells(bullpen_route_cells),
    .o_route_len(bullpen_route_len),
    .o_route_ready(bullpen_route_ready)
);

StepperDrv8825 #(
    .HALF_PERIOD_CYCLES(2500),
    .DIR_LEVEL(1'b1),
    .MICROSTEP_MODE(3'b101)
) stepper_motor_0 (
    .i_clk(CLOCK_50),
    .i_rst_n(reset_n),
    .i_stop(stepper0_stop_cmd),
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
    .i_rst_n(reset_n),
    .i_stop(stepper1_stop_cmd),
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
    .PULSE_B_US(1250),
    .RAMP_STEP_US(50)
) mg996r_servo (
    .i_clk(CLOCK_50),
    .i_rst_n(reset_n),
    .i_target_b(mg996r_target_b),
    .o_pwm(mg996r_pwm)
);
                 

// Flash Config
assign	FL_RST_N = reset_n;
assign	FL_WP_N = 1'b1;
//	FL_RY,

///////////////////////////////////////////
// LCD config
assign LCD_BLON = 0; // not supported
assign LCD_ON = 1'b1; // alwasy on

wire io_dir;
wire action;
assign io_dir = KEY[0] & action;

///////////////////////////////////////////
// GPIO
assign GPIO[0] = stepper0_gpio[0];
assign GPIO[1] = stepper0_dir_level;
assign GPIO[7:2] = stepper0_gpio[7:2];
assign GPIO[8] = 1'bz;
assign GPIO[9] = stepper1_dir_level;
assign GPIO[15:10] = stepper1_gpio[7:2];
assign GPIO[16] = stepper1_gpio[0];
assign GPIO[17] = mg996r_pwm;
assign GPIO[31:18] = 14'hzzzz;
assign GPIO[35:32] = 4'hz;
assign stepper0_limit_stop = GPIO[32];
assign stepper1_limit_stop = GPIO[33];

///////////////////////////////////////////
// HSMC
assign HSMC_D[1:0] = (io_dir)?HSMC_D[3:2]:2'hz;
assign HSMC_D[3:2] = (io_dir)?HSMC_D[1:0]:2'hz;

assign HSMC_TX_D_P = HSMC_RX_D_P;
//assign HSMC_TX_D_N = HSMC_RX_D_N;

//assign HSMC_CLKOUT_N1 = HSMC_CLKIN_N1;
//assign HSMC_CLKOUT_N2 = HSMC_CLKIN_N2;
assign HSMC_CLKOUT_P1 = HSMC_CLKIN_P1;
assign HSMC_CLKOUT_P2 = HSMC_CLKIN_P2;
assign HSMC_CLKOUT0 = HSMC_CLKIN0;

///////////////////////////////////////////
// NET
assign ENET0_GTX_CLK = ENET0_INT_N;
//assign ENET0_GTX_CLK = ENET0_MDIO;
assign ENET0_MDC = ENET0_RX_COL;
assign ENET0_RST_N = ENET0_RX_CRS;
//assign ENET0_RX_CLK = ENET0_RX_DV;
assign ENET0_TX_DATA = ENET0_RX_DATA;
assign ENET0_TX_EN = ENET0_RX_ER;
assign ENET0_TX_ER = ENET0_TX_CLK;

assign ENET1_GTX_CLK = ENET1_INT_N;
//assign ENET1_GTX_CLK = ENET1_MDIO;
assign ENET1_MDC = ENET1_RX_COL;
assign ENET1_RST_N = ENET1_RX_CRS;
//assign ENET1_RX_CLK = ENET1_RX_DV;
assign ENET1_TX_DATA = ENET1_RX_DATA;
assign ENET1_TX_EN = ENET1_RX_ER;
assign ENET1_TX_ER = ENET1_TX_CLK;

//assign ?? = {ENET0_MDIO, ENET0_RX_CLK, ENET0_RX_DV};
//assign ?? = {ENET1_MDIO, ENET1_RX_CLK, ENET1_RX_DV};

///////////////////////////////////////////
// TV
assign TD_RESET_N = TD_VS;
assign action = FL_RY & TD_HS & TD_CLK27 & (TD_DATA == 8'hff);

///////////////////////////////////////////
// ps2
assign PS2_CLK = PS2_DAT;
assign PS2_CLK2 = PS2_DAT2;

endmodule
