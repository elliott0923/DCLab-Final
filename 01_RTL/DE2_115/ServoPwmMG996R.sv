module ServoPwmMG996R #(
    parameter integer CLK_HZ      = 50000000,
    parameter integer PERIOD_US   = 20000,
    parameter integer PULSE_A_US  = 1000,
    parameter integer PULSE_B_US  = 1500,
    parameter integer RAMP_STEP_US = 10
) (
    input  logic i_clk,
    input  logic i_rst_n,
    input  logic i_target_b,
    output logic o_pwm
);

localparam integer CYCLES_PER_US = CLK_HZ / 1000000;
localparam integer PERIOD_CYCLES = PERIOD_US * CYCLES_PER_US;
localparam integer PULSE_A_CYCLES = PULSE_A_US * CYCLES_PER_US;
localparam integer PULSE_B_CYCLES = PULSE_B_US * CYCLES_PER_US;
localparam integer RAMP_STEP_CYCLES = RAMP_STEP_US * CYCLES_PER_US;

logic [31:0] pwm_cnt;
logic [31:0] current_pulse_cycles;
logic [31:0] target_pulse_cycles;
logic target_meta;
logic target_sync;
wire frame_end;

assign target_pulse_cycles = target_sync ? PULSE_B_CYCLES : PULSE_A_CYCLES;
assign frame_end = (pwm_cnt == PERIOD_CYCLES - 1);

always_ff @(posedge i_clk or negedge i_rst_n) begin
    if (!i_rst_n) begin
        pwm_cnt <= 32'd0;
        current_pulse_cycles <= PULSE_A_CYCLES;
        target_meta <= 1'b0;
        target_sync <= 1'b0;
        o_pwm <= 1'b0;
    end else begin
        target_meta <= i_target_b;
        target_sync <= target_meta;

        if (frame_end) pwm_cnt <= 32'd0;
        else pwm_cnt <= pwm_cnt + 32'd1;

        if (frame_end) begin
            if (current_pulse_cycles + RAMP_STEP_CYCLES < target_pulse_cycles) begin
                current_pulse_cycles <= current_pulse_cycles + RAMP_STEP_CYCLES;
            end else if (current_pulse_cycles > target_pulse_cycles + RAMP_STEP_CYCLES) begin
                current_pulse_cycles <= current_pulse_cycles - RAMP_STEP_CYCLES;
            end else begin
                current_pulse_cycles <= target_pulse_cycles;
            end
        end

        o_pwm <= (pwm_cnt < current_pulse_cycles);
    end
end

endmodule
