module MouseVgaCheckRenderer (
    input  logic [9:0] i_x,
    input  logic [9:0] i_y,
    input  logic       i_visible,
    input  logic [9:0] i_mouse_x,
    input  logic [9:0] i_mouse_y,
    input  logic       i_left_down,
    output logic [7:0] o_r,
    output logic [7:0] o_g,
    output logic [7:0] o_b
);

localparam BOX_X0 = 10'd220;
localparam BOX_Y0 = 10'd150;
localparam BOX_W  = 10'd200;
localparam BOX_H  = 10'd120;

logic in_box;
logic cursor_h;
logic cursor_v;
logic cursor_dot;

assign in_box = (i_x >= BOX_X0) && (i_x < BOX_X0 + BOX_W) &&
                (i_y >= BOX_Y0) && (i_y < BOX_Y0 + BOX_H);

assign cursor_h = (i_y == i_mouse_y) &&
                  (i_x >= i_mouse_x) &&
                  (i_x < i_mouse_x + 10'd16);
assign cursor_v = (i_x == i_mouse_x) &&
                  (i_y >= i_mouse_y) &&
                  (i_y < i_mouse_y + 10'd16);
assign cursor_dot = (i_x >= i_mouse_x) && (i_x < i_mouse_x + 10'd4) &&
                    (i_y >= i_mouse_y) && (i_y < i_mouse_y + 10'd4);

always_comb begin
    o_r = 8'h00;
    o_g = 8'h00;
    o_b = 8'h00;

    if (i_visible) begin
        o_r = 8'h14;
        o_g = 8'h16;
        o_b = 8'h20;

        if (in_box) begin
            if (i_left_down) begin
                o_r = 8'hf2;
                o_g = 8'h5f;
                o_b = 8'h5c;
            end else begin
                o_r = 8'h34;
                o_g = 8'hc7;
                o_b = 8'h59;
            end
        end

        if (cursor_h || cursor_v || cursor_dot) begin
            o_r = 8'hff;
            o_g = 8'hff;
            o_b = 8'hff;
        end
    end
end

endmodule
