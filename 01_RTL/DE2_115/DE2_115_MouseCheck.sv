module DE2_115_MouseCheck (
    input CLOCK_50,
    input [3:0] KEY,
    input [17:0] SW,
    output [8:0] LEDG,
    output [17:0] LEDR,
    output [7:0] VGA_B,
    output VGA_BLANK_N,
    output VGA_CLK,
    output [7:0] VGA_G,
    output VGA_HS,
    output [7:0] VGA_R,
    output VGA_SYNC_N,
    output VGA_VS,
    inout [15:0] OTG_DATA,
    output [1:0] OTG_ADDR,
    output OTG_CS_N,
    output OTG_WR_N,
    output OTG_RD_N,
    input OTG_INT,
    output OTG_RST_N
);

logic rst_n;
logic clk25;
logic [9:0] vga_x;
logic [9:0] vga_y;
logic vga_visible;
logic report_valid;
logic [7:0] report_buttons;
logic [7:0] report_dx;
logic [7:0] report_dy;
logic [9:0] mouse_x;
logic [9:0] mouse_y;
logic left_down;
logic left_click;
logic [21:0] tick_cnt;

assign rst_n = KEY[0];

always_ff @(posedge CLOCK_50 or negedge rst_n) begin
    if (!rst_n) begin
        clk25 <= 1'b0;
    end else begin
        clk25 <= ~clk25;
    end
end

VgaSync vga_sync (
    .i_clk(clk25),
    .i_rst_n(rst_n),
    .o_x(vga_x),
    .o_y(vga_y),
    .o_visible(vga_visible),
    .o_hs(VGA_HS),
    .o_vs(VGA_VS)
);

// Temporary local test packet source:
// KEY1/KEY2 move left/right, KEY3 moves up, SW[0] moves down, SW[1] acts as left button.
// Replace this block with Nios/ISP1362 HID reports for true USB mouse input.
always_ff @(posedge CLOCK_50 or negedge rst_n) begin
    if (!rst_n) begin
        tick_cnt <= 22'd0;
        report_valid <= 1'b0;
        report_buttons <= 8'd0;
        report_dx <= 8'd0;
        report_dy <= 8'd0;
    end else begin
        report_valid <= 1'b0;
        tick_cnt <= tick_cnt + 22'd1;

        if (tick_cnt == 22'd0) begin
            report_valid <= 1'b1;
            report_buttons <= {7'd0, SW[1]};

            if (!KEY[1]) report_dx <= 8'hfc;
            else if (!KEY[2]) report_dx <= 8'h04;
            else report_dx <= 8'h00;

            if (!KEY[3]) report_dy <= 8'h04;
            else if (SW[0]) report_dy <= 8'hfc;
            else report_dy <= 8'h00;
        end
    end
end

MousePointerCore mouse_core (
    .i_clk(CLOCK_50),
    .i_rst_n(rst_n),
    .i_report_valid(report_valid),
    .i_buttons(report_buttons),
    .i_dx(report_dx),
    .i_dy(report_dy),
    .o_mouse_x(mouse_x),
    .o_mouse_y(mouse_y),
    .o_left_down(left_down),
    .o_left_click(left_click)
);

MouseVgaCheckRenderer renderer (
    .i_x(vga_x),
    .i_y(vga_y),
    .i_visible(vga_visible),
    .i_mouse_x(mouse_x),
    .i_mouse_y(mouse_y),
    .i_left_down(left_down),
    .o_r(VGA_R),
    .o_g(VGA_G),
    .o_b(VGA_B)
);

assign VGA_CLK = clk25;
assign VGA_BLANK_N = vga_visible;
assign VGA_SYNC_N = 1'b0;

assign LEDG[0] = left_down;
assign LEDG[1] = left_click;
assign LEDG[2] = OTG_INT;
assign LEDG[8:3] = 6'd0;
assign LEDR[9:0] = mouse_x;
assign LEDR[17:10] = mouse_y[7:0];

// USB OTG is held in reset in this RTL-only checker.
// True USB mouse support should drive these through the ISP1362/Nios host stack.
assign OTG_DATA = 16'hzzzz;
assign OTG_ADDR = 2'd0;
assign OTG_CS_N = 1'b1;
assign OTG_WR_N = 1'b1;
assign OTG_RD_N = 1'b1;
assign OTG_RST_N = 1'b0;

endmodule
