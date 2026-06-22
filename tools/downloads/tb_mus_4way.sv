`timescale 1ns/1ps

module tb_mus_4way;
    logic clk = 1'b0;
    logic rst_n = 1'b0;
    logic start_mus = 1'b0;
    logic [99:0] player_board = 100'd0;
    logic [399:0] area_map = 400'd0;
    logic [3:0] solver_start;
    logic [123:0] solver_masks;
    logic [3:0] solver_done = 4'd0;
    logic [3:0] solver_is_unsat = 4'd0;
    logic [3:0] solver_timed_out = 4'd0;
    logic [399:0] solver_solutions = 400'd0;
    logic [30:0] final_mus;
    logic mus_done;
    logic mus_too_large;
    logic mus_timeout;

    integer lane_countdown [0:3];
    logic [30:0] captured_mask [0:3];
    integer lane;
    integer solver_calls;
    logic saw_parallel_batch;

    always #5 clk = ~clk;

    function automatic [30:0] lane_mask;
        input integer lane_id;
        begin
            case (lane_id)
                0: lane_mask = solver_masks[30:0];
                1: lane_mask = solver_masks[61:31];
                2: lane_mask = solver_masks[92:62];
                default: lane_mask = solver_masks[123:93];
            endcase
        end
    endfunction

    MusExtractor #(
        .MAX_SIZE_MUS(3),
        .WITNESS_CACHE_SIZE(8)
    ) dut (
        .clk(clk),
        .rst_n(rst_n),
        .start_mus(start_mus),
        .player_board(player_board),
        .area_map(area_map),
        .solver_start(solver_start),
        .solver_masks(solver_masks),
        .solver_done(solver_done),
        .solver_is_unsat(solver_is_unsat),
        .solver_timed_out(solver_timed_out),
        .solver_solutions(solver_solutions),
        .final_mus(final_mus),
        .mus_done(mus_done),
        .mus_too_large(mus_too_large),
        .mus_timeout(mus_timeout)
    );

    always @(posedge clk) begin
        solver_done <= 4'd0;
        solver_is_unsat <= 4'd0;

        if ((solver_start[0] + solver_start[1] +
             solver_start[2] + solver_start[3]) > 1)
            saw_parallel_batch <= 1'b1;

        for (lane = 0; lane < 4; lane = lane + 1) begin
            if (solver_start[lane]) begin
                captured_mask[lane] <= lane_mask(lane);
                lane_countdown[lane] <= lane + 2;
                solver_calls <= solver_calls + 1;
            end else if (lane_countdown[lane] > 0) begin
                lane_countdown[lane] <= lane_countdown[lane] - 1;
                if (lane_countdown[lane] == 1) begin
                    solver_done[lane] <= 1'b1;
                    // The mock problem is UNSAT exactly when rules 0 and 10
                    // are both enabled. This makes {0,10} the unique SMUS.
                    solver_is_unsat[lane] <=
                        captured_mask[lane][0] && captured_mask[lane][10];
                end
            end
        end
    end

    task reset_dut;
        begin
            rst_n = 1'b0;
            start_mus = 1'b0;
            player_board = 100'd0;
            solver_calls = 0;
            saw_parallel_batch = 1'b0;
            for (lane = 0; lane < 4; lane = lane + 1) begin
                lane_countdown[lane] = 0;
                captured_mask[lane] = 31'd0;
            end
            repeat (4) @(posedge clk);
            rst_n = 1'b1;
            repeat (2) @(posedge clk);
        end
    endtask

    initial begin
        reset_dut();

        // Three non-adjacent fixed cows in row 0 make rule 0 UNSAT alone.
        player_board[0] = 1'b1;
        player_board[2] = 1'b1;
        player_board[4] = 1'b1;
        @(negedge clk);
        start_mus = 1'b1;
        wait (mus_done);
        if (final_mus !== 31'h00000001)
            $fatal(1, "singleton result mismatch: %h", final_mus);
        if (solver_calls != 0)
            $fatal(1, "singleton path unexpectedly called a solver");

        start_mus = 1'b0;
        repeat (3) @(posedge clk);
        reset_dut();

        start_mus = 1'b1;
        wait (mus_done);
        if (final_mus !== ((31'd1 << 0) | (31'd1 << 10)))
            $fatal(1, "4-way SMUS result mismatch: %h", final_mus);
        if (!saw_parallel_batch)
            $fatal(1, "extractor never launched a parallel batch");
        if (mus_timeout || mus_too_large)
            $fatal(1, "extractor reported timeout/size failure");

        $display("PASS: singleton fast path and 4-way cardinality search");
        $finish;
    end
endmodule
