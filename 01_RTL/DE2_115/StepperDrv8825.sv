module StepperDrv8825 #(
    parameter integer HALF_PERIOD_CYCLES = 2500,
    parameter         DIR_LEVEL          = 1'b1,
    parameter [2:0]   MICROSTEP_MODE     = 3'b101
) (
    input  logic i_clk,
    input  logic i_rst_n,
    input  logic i_stop,
    output logic o_step,
    output logic o_dir,
    output logic o_enable_n,
    output logic o_sleep_n,
    output logic o_reset_n,
    output logic o_ms1,
    output logic o_ms2,
    output logic o_ms3
);

logic [31:0] div_cnt;

always_ff @(posedge i_clk or negedge i_rst_n or posedge i_stop) begin
    if (!i_rst_n || i_stop) begin
        div_cnt <= 32'd0;
        o_step <= 1'b0;
    end else if (div_cnt == HALF_PERIOD_CYCLES - 1) begin
        div_cnt <= 32'd0;
        o_step <= ~o_step;
    end else begin
        div_cnt <= div_cnt + 32'd1;
    end
end

assign o_dir = DIR_LEVEL;
assign o_enable_n = 1'b0;
assign o_sleep_n = 1'b1;
assign o_reset_n = 1'b1;
assign {o_ms3, o_ms2, o_ms1} = MICROSTEP_MODE;

endmodule
