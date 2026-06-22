module VgaSync (
    input  logic       i_clk,
    input  logic       i_rst_n,
    output logic [9:0] o_x,
    output logic [9:0] o_y,
    output logic       o_visible,
    output logic       o_hs,
    output logic       o_vs
);

localparam H_VISIBLE = 10'd640;
localparam H_FRONT   = 10'd16;
localparam H_SYNC    = 10'd96;
localparam H_BACK    = 10'd48;
localparam H_TOTAL   = H_VISIBLE + H_FRONT + H_SYNC + H_BACK;

localparam V_VISIBLE = 10'd480;
localparam V_FRONT   = 10'd10;
localparam V_SYNC    = 10'd2;
localparam V_BACK    = 10'd33;
localparam V_TOTAL   = V_VISIBLE + V_FRONT + V_SYNC + V_BACK;

logic [9:0] h_cnt;
logic [9:0] v_cnt;

assign o_x = h_cnt;
assign o_y = v_cnt;
assign o_visible = (h_cnt < H_VISIBLE) && (v_cnt < V_VISIBLE);
assign o_hs = ~((h_cnt >= H_VISIBLE + H_FRONT) && (h_cnt < H_VISIBLE + H_FRONT + H_SYNC));
assign o_vs = ~((v_cnt >= V_VISIBLE + V_FRONT) && (v_cnt < V_VISIBLE + V_FRONT + V_SYNC));

always_ff @(posedge i_clk or negedge i_rst_n) begin
    if (!i_rst_n) begin
        h_cnt <= 10'd0;
        v_cnt <= 10'd0;
    end else begin
        if (h_cnt == H_TOTAL - 10'd1) begin
            h_cnt <= 10'd0;
            if (v_cnt == V_TOTAL - 10'd1) begin
                v_cnt <= 10'd0;
            end else begin
                v_cnt <= v_cnt + 10'd1;
            end
        end else begin
            h_cnt <= h_cnt + 10'd1;
        end
    end
end

endmodule
