`timescale 1ns/1ps

module tb_MusExtractor;
    reg clk = 1'b0;
    reg rst_n = 1'b0;
    reg start_mus = 1'b0;
    reg [99:0] player_board = 100'd0;
    wire [3:0] solver_start;
    wire [123:0] solver_masks;
    wire [30:0] final_mus;
    wire mus_done;
    wire mus_too_large;
    wire mus_timeout;

    always #10 clk = ~clk;

    MusExtractor uut (
        .clk(clk),
        .rst_n(rst_n),
        .start_mus(start_mus),
        .player_board(player_board),
        .area_map(400'd0),
        .solver_start(solver_start),
        .solver_masks(solver_masks),
        .solver_done(4'd0),
        .solver_is_unsat(4'd0),
        .solver_timed_out(4'd0),
        .solver_solutions(400'd0),
        .final_mus(final_mus),
        .mus_done(mus_done),
        .mus_too_large(mus_too_large),
        .mus_timeout(mus_timeout)
    );

    initial begin
        // Three non-adjacent fixed cows in row 0 are a singleton conflict.
        player_board[0] = 1'b1;
        player_board[2] = 1'b1;
        player_board[4] = 1'b1;

        repeat (3) @(posedge clk);
        rst_n = 1'b1;
        repeat (2) @(posedge clk);
        @(negedge clk);
        start_mus = 1'b1;

        wait (mus_done);
        if (final_mus !== 31'h00000001)
            $fatal(1, "Expected singleton Row 0 MUS, got %h", final_mus);
        if (solver_start !== 4'd0)
            $fatal(1, "Singleton fast path unexpectedly started a solver");
        if (mus_too_large || mus_timeout)
            $fatal(1, "Singleton fast path reported failure");

        $display("PASS: singleton Row 0 MUS found without DFS.");
        $finish;
    end
endmodule
