`timescale 1ns/1ps

module tb_mus_timeout;
    logic clk = 1'b0;
    logic rst_n = 1'b0;
    logic start_mus = 1'b0;
    logic [3:0] solver_done = 4'd0;
    logic [3:0] solver_is_unsat = 4'd0;
    logic [3:0] solver_timed_out = 4'd0;
    logic [3:0] solver_start;
    logic [123:0] solver_masks;
    logic [30:0] final_mus;
    logic mus_done;
    logic mus_too_large;
    logic mus_timeout;

    always #10 clk = ~clk;

    MusExtractor #(.MAX_SIZE_MUS(7)) uut (
        .clk(clk),
        .rst_n(rst_n),
        .start_mus(start_mus),
        .player_board(100'd0),
        .area_map(400'd0),
        .solver_start(solver_start),
        .solver_masks(solver_masks),
        .solver_done(solver_done),
        .solver_is_unsat(solver_is_unsat),
        .solver_timed_out(solver_timed_out),
        .solver_solutions(400'd0),
        .final_mus(final_mus),
        .mus_done(mus_done),
        .mus_too_large(mus_too_large),
        .mus_timeout(mus_timeout)
    );

    initial begin
        repeat (3) @(posedge clk);
        rst_n = 1'b1;
        @(negedge clk);
        start_mus = 1'b1;

        wait (solver_start[0]);
        repeat (2) @(posedge clk);
        @(negedge clk);
        solver_timed_out[0] = 1'b1;
        solver_done[0] = 1'b1;
        @(negedge clk);
        solver_done = 4'd0;
        solver_timed_out = 4'd0;

        wait (mus_done);
        if (!mus_timeout) $fatal(1, "MUS did not propagate solver timeout");
        if (final_mus != 31'd0) $fatal(1, "MUS exposed an unproven result after timeout");
        if (mus_too_large) $fatal(1, "Timeout was confused with size-limit failure");

        $display("PASS: MUS aborts without publishing a result after solver timeout.");
        $finish;
    end
endmodule
