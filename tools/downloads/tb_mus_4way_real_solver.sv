`timescale 1ns/1ps

module tb_mus_4way_real_solver;
    logic clk = 1'b0;
    logic rst_n = 1'b0;
    logic start_mus = 1'b0;
    logic [99:0] player_board = 100'd0;
    logic [399:0] area_map = 400'd0;
    logic [3:0] solver_start;
    logic [123:0] solver_masks;
    logic [3:0] solver_done;
    logic [3:0] solver_unsat;
    logic [3:0] solver_timeout;
    logic [399:0] solver_solutions;
    logic [30:0] final_mus;
    logic mus_done;
    logic mus_too_large;
    logic mus_timeout;
    integer cell_id;

    always #5 clk = ~clk;

    MusExtractor #(.MAX_SIZE_MUS(2)) extractor (
        .clk(clk),
        .rst_n(rst_n),
        .start_mus(start_mus),
        .player_board(player_board),
        .area_map(area_map),
        .solver_start(solver_start),
        .solver_masks(solver_masks),
        .solver_done(solver_done),
        .solver_is_unsat(solver_unsat),
        .solver_timed_out(solver_timeout),
        .solver_solutions(solver_solutions),
        .final_mus(final_mus),
        .mus_done(mus_done),
        .mus_too_large(mus_too_large),
        .mus_timeout(mus_timeout)
    );

    MaskedBullpenSolver #(.MAX_SEARCH_CYCLES(32'd1_000_000)) solver0 (
        .clk(clk), .rst_n(rst_n), .start(solver_start[0]),
        .rule_mask(solver_masks[30:0]), .area_map_in(area_map),
        .player_cows(player_board), .unsat_flag(solver_unsat[0]),
        .timeout_flag(solver_timeout[0]), .solution_board(solver_solutions[99:0]),
        .done(solver_done[0])
    );
    MaskedBullpenSolver #(.MAX_SEARCH_CYCLES(32'd1_000_000)) solver1 (
        .clk(clk), .rst_n(rst_n), .start(solver_start[1]),
        .rule_mask(solver_masks[61:31]), .area_map_in(area_map),
        .player_cows(player_board), .unsat_flag(solver_unsat[1]),
        .timeout_flag(solver_timeout[1]), .solution_board(solver_solutions[199:100]),
        .done(solver_done[1])
    );
    MaskedBullpenSolver #(.MAX_SEARCH_CYCLES(32'd1_000_000)) solver2 (
        .clk(clk), .rst_n(rst_n), .start(solver_start[2]),
        .rule_mask(solver_masks[92:62]), .area_map_in(area_map),
        .player_cows(player_board), .unsat_flag(solver_unsat[2]),
        .timeout_flag(solver_timeout[2]), .solution_board(solver_solutions[299:200]),
        .done(solver_done[2])
    );
    MaskedBullpenSolver #(.MAX_SEARCH_CYCLES(32'd1_000_000)) solver3 (
        .clk(clk), .rst_n(rst_n), .start(solver_start[3]),
        .rule_mask(solver_masks[123:93]), .area_map_in(area_map),
        .player_cows(player_board), .unsat_flag(solver_unsat[3]),
        .timeout_flag(solver_timeout[3]), .solution_board(solver_solutions[399:300]),
        .done(solver_done[3])
    );

    initial begin
        // Area 0 contains only cells (0,0) and (1,0). Row 0 already has
        // exactly two fixed cows, while area 0 has one fixed cow at (1,0).
        // Row 0 and area 0 are each SAT alone, but UNSAT together.
        for (cell_id = 0; cell_id < 100; cell_id = cell_id + 1)
            area_map[cell_id * 4 +: 4] = 4'd1;
        area_map[0 * 4 +: 4] = 4'd0;
        area_map[10 * 4 +: 4] = 4'd0;
        player_board[2] = 1'b1;
        player_board[4] = 1'b1;
        player_board[10] = 1'b1;

        repeat (4) @(posedge clk);
        rst_n = 1'b1;
        repeat (2) @(posedge clk);
        @(negedge clk);
        start_mus = 1'b1;

        wait (mus_done);
        if (final_mus !== ((31'd1 << 0) | (31'd1 << 20)))
            $fatal(1, "real-solver SMUS mismatch: %h", final_mus);
        if (mus_timeout || mus_too_large)
            $fatal(1, "real-solver integration timed out or exceeded size");

        $display("PASS: four real masked solvers found the size-2 SMUS");
        $finish;
    end
endmodule
