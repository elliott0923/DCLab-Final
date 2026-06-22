module MousePointerCore (
    input  logic       i_clk,
    input  logic       i_rst_n,
    input  logic       i_report_valid,
    input  logic [7:0] i_buttons,
    input  logic [7:0] i_dx,
    input  logic [7:0] i_dy,
    output logic [9:0] o_mouse_x,
    output logic [9:0] o_mouse_y,
    output logic       o_left_down,
    output logic       o_left_click
);

logic [9:0] next_x;
logic [9:0] next_y;
logic left_prev;
logic left_now;

wire signed [8:0] dx_signed = {i_dx[7], i_dx};
wire signed [8:0] dy_signed = {i_dy[7], i_dy};
wire signed [10:0] x_sum = $signed({1'b0, o_mouse_x}) + dx_signed;
wire signed [10:0] y_sum = $signed({1'b0, o_mouse_y}) - dy_signed;

assign left_now = i_buttons[0];

always @(*) begin
    if (x_sum < 11'sd0) begin
        next_x = 10'd0;
    end else if (x_sum > 11'sd639) begin
        next_x = 10'd639;
    end else begin
        next_x = x_sum[9:0];
    end

    if (y_sum < 11'sd0) begin
        next_y = 10'd0;
    end else if (y_sum > 11'sd479) begin
        next_y = 10'd479;
    end else begin
        next_y = y_sum[9:0];
    end
end

always_ff @(posedge i_clk or negedge i_rst_n) begin
    if (!i_rst_n) begin
        o_mouse_x <= 10'd320;
        o_mouse_y <= 10'd240;
        o_left_down <= 1'b0;
        o_left_click <= 1'b0;
        left_prev <= 1'b0;
    end else begin
        o_left_click <= 1'b0;

        if (i_report_valid) begin
            o_mouse_x <= next_x;
            o_mouse_y <= next_y;
            o_left_down <= left_now;
            o_left_click <= left_now & ~left_prev;
            left_prev <= left_now;
        end
    end
end

endmodule
