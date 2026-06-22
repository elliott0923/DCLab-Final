`timescale 1ns/1ps

module tb_solver_timeout;
    logic clk = 1'b0;
    logic rst_n = 1'b0;
    logic start = 1'b0;
    logic unsat_flag;
    logic timeout_flag;
    logic [99:0] solution_board;
    logic done;

    always #10 clk = ~clk;

    MaskedBullpenSolver #(
        .MAX_SEARCH_CYCLES(32'd1)
    ) uut (
        .clk(clk),
        .rst_n(rst_n),
        .start(start),
        .rule_mask(31'h7fffffff),
        .area_map_in(400'd0),
        .player_cows(100'd0),
        .unsat_flag(unsat_flag),
        .timeout_flag(timeout_flag),
        .solution_board(solution_board),
        .done(done)
    );

    initial begin
        repeat (3) @(posedge clk);
        rst_n = 1'b1;
        @(negedge clk);
        start = 1'b1;
        @(negedge clk);
        start = 1'b0;

        wait (done);
        if (!timeout_flag) $fatal(1, "Expected timeout_flag for one-cycle bound");
        if (unsat_flag) $fatal(1, "Timeout was incorrectly reported as UNSAT");

        $display("PASS: timeout is reported as UNKNOWN, not UNSAT.");
        $finish;
    end
endmodule
