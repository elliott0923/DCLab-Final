module BullpenFpgaCore (
    input  logic        i_clk,
    input  logic        i_rst_n,
    input  logic        i_key_show_map,
    input  logic        i_key_solve,
    input  logic [9:0]  i_vga_x,
    input  logic [9:0]  i_vga_y,
    input  logic        i_vga_visible,
    output logic [7:0]  o_vga_r,
    output logic [7:0]  o_vga_g,
    output logic [7:0]  o_vga_b,
    output logic [17:0] o_ledr,
    output logic [8:0]  o_ledg,

    output logic [19:0] o_sram_addr,
    inout  wire  [15:0] io_sram_dq,
    output logic        o_sram_ce_n,
    output logic        o_sram_lb_n,
    output logic        o_sram_oe_n,
    output logic        o_sram_ub_n,
    output logic        o_sram_we_n
);

localparam [30:0] ALL_RULES = 31'h7fffffff;

logic [399:0] area_map_reg;
logic [399:0] area_map_from_sram;
logic [99:0] solution_board;
logic [99:0] solution_latched;
logic solver_start;
logic solver_done;
logic solver_unsat;
logic solver_timeout;
logic solver_busy;
logic map_loaded;
logic solution_valid;
logic sram_init_done;
logic sram_read_busy;
logic sram_read_done;
logic sram_read_start;

BullpenSramMapStore map_store (
    .i_clk(i_clk),
    .i_rst_n(i_rst_n),
    .i_read_start(sram_read_start),
    .o_init_done(sram_init_done),
    .o_read_busy(sram_read_busy),
    .o_read_done(sram_read_done),
    .o_area_map(area_map_from_sram),
    .o_sram_addr(o_sram_addr),
    .io_sram_dq(io_sram_dq),
    .o_sram_ce_n(o_sram_ce_n),
    .o_sram_lb_n(o_sram_lb_n),
    .o_sram_oe_n(o_sram_oe_n),
    .o_sram_ub_n(o_sram_ub_n),
    .o_sram_we_n(o_sram_we_n)
);

MaskedBullpenSolver solver (
    .clk(i_clk),
    .rst_n(i_rst_n),
    .start(solver_start),
    .rule_mask(ALL_RULES),
    .area_map_in(area_map_reg),
    .player_cows(100'd0),
    .unsat_flag(solver_unsat),
    .timeout_flag(solver_timeout),
    .solution_board(solution_board),
    .done(solver_done)
);

always_ff @(posedge i_clk or negedge i_rst_n) begin
    if (!i_rst_n) begin
        area_map_reg <= 400'd0;
        solver_start <= 1'b0;
        sram_read_start <= 1'b0;
        solver_busy <= 1'b0;
        map_loaded <= 1'b0;
        solution_valid <= 1'b0;
        solution_latched <= 100'd0;
    end else begin
        solver_start <= 1'b0;
        sram_read_start <= 1'b0;

        if (i_key_show_map && sram_init_done && !sram_read_busy && !solver_busy) begin
            sram_read_start <= 1'b1;
            solution_valid <= 1'b0;
            solution_latched <= 100'd0;
        end

        if (sram_read_done) begin
            area_map_reg <= area_map_from_sram;
            map_loaded <= 1'b1;
        end

        if (i_key_solve && map_loaded && !solver_busy) begin
            solver_start <= 1'b1;
            solver_busy <= 1'b1;
            solution_valid <= 1'b0;
        end

        if (solver_done) begin
            solver_busy <= 1'b0;
            if (!solver_unsat && !solver_timeout) begin
                solution_latched <= solution_board;
                solution_valid <= 1'b1;
            end
        end
    end
end

BullpenVgaRenderer renderer (
    .i_x(i_vga_x),
    .i_y(i_vga_y),
    .i_visible(i_vga_visible),
    .i_show_map(map_loaded),
    .i_show_solution(solution_valid),
    .i_solver_busy(solver_busy),
    .i_solver_done(solution_valid || solver_unsat || solver_timeout),
    .i_solver_unsat(solver_unsat || solver_timeout),
    .i_area_map(area_map_reg),
    .i_solution_board(solution_latched),
    .o_r(o_vga_r),
    .o_g(o_vga_g),
    .o_b(o_vga_b)
);

assign o_ledg[0] = map_loaded;
assign o_ledg[1] = solver_busy;
assign o_ledg[2] = solution_valid;
assign o_ledg[3] = solver_unsat;
assign o_ledg[4] = sram_init_done;
assign o_ledg[5] = sram_read_busy;
assign o_ledg[8:6] = 3'd0;

assign o_ledr[0] = i_key_show_map;
assign o_ledr[1] = i_key_solve;
assign o_ledr[2] = solver_start;
assign o_ledr[17:3] = 15'd0;

endmodule
