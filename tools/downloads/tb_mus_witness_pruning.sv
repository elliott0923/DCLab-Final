`timescale 1ns/1ps

module tb_mus_witness_pruning;
    logic clk = 1'b0;
    logic rst_n = 1'b0;
    logic start_mus = 1'b0;
    logic [399:0] area_map = 400'd0;
    logic [99:0] witness_board = 100'd0;
    logic [3:0] solver_start;
    logic [123:0] solver_masks;
    logic [3:0] solver_done = 4'd0;
    logic [3:0] solver_is_unsat = 4'd0;
    logic [399:0] solver_solutions;
    logic [30:0] final_mus;
    logic mus_done;
    logic mus_too_large;
    logic mus_timeout;

    integer countdown [0:3];
    logic [30:0] saved_mask [0:3];
    integer lane;
    integer row_id;
    integer col_id;
    integer solver_calls = 0;

    always #5 clk = ~clk;

    assign solver_solutions = {4{witness_board}};

    function automatic [30:0] get_mask;
        input integer lane_id;
        begin
            case (lane_id)
                0: get_mask = solver_masks[30:0];
                1: get_mask = solver_masks[61:31];
                2: get_mask = solver_masks[92:62];
                default: get_mask = solver_masks[123:93];
            endcase
        end
    endfunction

    MusExtractor #(.MAX_SIZE_MUS(2)) dut (
        .clk(clk),
        .rst_n(rst_n),
        .start_mus(start_mus),
        .player_board(100'd0),
        .area_map(area_map),
        .solver_start(solver_start),
        .solver_masks(solver_masks),
        .solver_done(solver_done),
        .solver_is_unsat(solver_is_unsat),
        .solver_timed_out(4'd0),
        .solver_solutions(solver_solutions),
        .final_mus(final_mus),
        .mus_done(mus_done),
        .mus_too_large(mus_too_large),
        .mus_timeout(mus_timeout)
    );

    always @(posedge clk) begin
        solver_done <= 4'd0;
        solver_is_unsat <= 4'd0;
        for (lane = 0; lane < 4; lane = lane + 1) begin
            if (solver_start[lane]) begin
                saved_mask[lane] <= get_mask(lane);
                countdown[lane] <= 2;
                solver_calls <= solver_calls + 1;
            end else if (countdown[lane] > 0) begin
                countdown[lane] <= countdown[lane] - 1;
                if (countdown[lane] == 1) begin
                    solver_done[lane] <= 1'b1;
                    // Abstract problem: area rule 0 plus adjacency is UNSAT.
                    solver_is_unsat[lane] <= saved_mask[lane][20] && saved_mask[lane][30];
                end
            end
        end
    end

    initial begin
        for (lane = 0; lane < 4; lane = lane + 1) begin
            countdown[lane] = 0;
            saved_mask[lane] = 31'd0;
        end

        // Area IDs follow rows. The witness has two adjacent cows per row,
        // so it satisfies all row and area rules but violates adjacency.
        for (row_id = 0; row_id < 10; row_id = row_id + 1) begin
            witness_board[row_id * 10] = 1'b1;
            witness_board[row_id * 10 + 1] = 1'b1;
            for (col_id = 0; col_id < 10; col_id = col_id + 1)
                area_map[(row_id * 10 + col_id) * 4 +: 4] = row_id[3:0];
        end

        repeat (4) @(posedge clk);
        rst_n = 1'b1;
        repeat (2) @(posedge clk);
        @(negedge clk);
        start_mus = 1'b1;

        wait (mus_done);
        if (final_mus !== ((31'd1 << 20) | (31'd1 << 30)))
            $fatal(1, "witness-pruned SMUS mismatch: %h", final_mus);
        if (solver_calls >= 300)
            $fatal(1, "witness pruning was ineffective, calls=%0d", solver_calls);

        $display("PASS: witness pruning reduced solver calls to %0d", solver_calls);
        $finish;
    end
endmodule
