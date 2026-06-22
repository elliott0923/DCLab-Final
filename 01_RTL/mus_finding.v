// ============================================================================
// Module      : MusExtractor
// Description : Cardinality-ordered SMUS search with eight parallel solvers,
//               singleton detection, SAT-witness pruning, and witness-based
//               rule ordering between cardinality layers.
// ============================================================================

module MusExtractor #(
    parameter MAX_SIZE_MUS = 7,
    parameter WITNESS_CACHE_SIZE = 8,
    parameter SOLVER_LANES = 8
)(
    input  wire         clk,
    input  wire         rst_n,
    input  wire         start_mus,
    input  wire [99:0]  player_board,
    input  wire [399:0] area_map,

    output reg  [SOLVER_LANES-1:0]     solver_start,
    output wire [SOLVER_LANES*31-1:0]  solver_masks,
    input  wire [SOLVER_LANES-1:0]     solver_done,
    input  wire [SOLVER_LANES-1:0]     solver_is_unsat,
    input  wire [SOLVER_LANES-1:0]     solver_timed_out,
    input  wire [SOLVER_LANES*100-1:0] solver_solutions,

    output reg  [30:0]  final_mus,
    output reg          mus_done,
    output reg          mus_too_large,
    output reg          mus_timeout
);

    localparam S_IDLE          = 4'd0;
    localparam S_PRECHECK      = 4'd1;
    localparam S_PRECHECK_WAIT = 4'd2;
    localparam S_FILL_BATCH    = 4'd3;
    localparam S_WAIT_BATCH    = 4'd4;
    localparam S_PROCESS_BATCH = 4'd5;
    localparam S_SORT_RULES    = 4'd6;
    localparam S_EVAL_CLEAR    = 4'd7;
    localparam S_EVAL_SCAN     = 4'd8;
    localparam S_EVAL_STORE    = 4'd9;
    localparam S_DONE          = 4'd10;
    localparam S_SINGLE_CLEAR  = 4'd11;
    localparam S_SINGLE_SCAN   = 4'd12;
    localparam S_SINGLE_CHECK  = 4'd13;

    reg [3:0] state;
    reg [3:0] cur_size;

    reg [4:0] rule_order [0:30];
    reg [7:0] rule_score [0:30];
    reg [4:0] ptr [0:7];
    reg [4:0] next_ptr [0:7];

    reg [30:0] lane_mask [0:SOLVER_LANES-1];
    reg [99:0] lane_solution [0:SOLVER_LANES-1];
    reg [SOLVER_LANES-1:0] lane_active;
    reg [SOLVER_LANES-1:0] lane_done_seen;
    reg [SOLVER_LANES-1:0] lane_unsat;
    reg [SOLVER_LANES-1:0] lane_timeout;
    reg [3:0] fill_count;
    reg [4:0] batch_count;
    reg [3:0] process_lane;
    reg       batch_is_last;

    reg [30:0] witness_cache [0:WITNESS_CACHE_SIZE-1];
    reg [WITNESS_CACHE_SIZE-1:0] witness_valid;
    reg [3:0] witness_write_ptr;

    reg [5:0] sort_index;
    reg [5:0] sort_pass;

    reg [3:0] eval_row_count [0:9];
    reg [3:0] eval_col_count [0:9];
    reg [6:0] eval_area_count [0:15];
    reg [6:0] eval_cell;
    reg [3:0] eval_row;
    reg [3:0] eval_col;
    reg [6:0] eval_cow_count;
    reg [6:0] eval_adj_pair_count;
    reg       eval_adjacency_ok;
    reg [30:0] evaluated_witness_mask;
    wire [3:0] eval_area_id = area_map[eval_cell * 4 +: 4];
    wire [6:0] eval_up_idx = (eval_cell >= 7'd10) ? eval_cell - 7'd10 : 7'd0;
    wire [6:0] eval_left_idx = (eval_col > 0) ? eval_cell - 7'd1 : 7'd0;
    wire [6:0] eval_up_left_idx = (eval_row > 0 && eval_col > 0) ? eval_cell - 7'd11 : 7'd0;
    wire [6:0] eval_up_right_idx = (eval_row > 0 && eval_col < 9) ? eval_cell - 7'd9 : 7'd0;

    reg        batch_any_unsat;
    reg        batch_any_timeout;
    reg [30:0] batch_first_unsat_mask;
    reg        batch_unsat_found;

    reg [30:0] singleton_conflicts;
    reg [30:0] singleton_mus;
    reg        singleton_found;
    integer singleton_i;

    reg [30:0] current_mask;
    reg        combo_done;
    reg        combo_found;
    reg        candidate_pruned;
    integer combo_i;
    integer combo_j;
    integer cache_i;
    integer eval_i;
    integer batch_i;

    integer reset_i;
    integer score_i;

    genvar lane_assign_i;
    generate
        for (lane_assign_i = 0; lane_assign_i < SOLVER_LANES; lane_assign_i = lane_assign_i + 1) begin : gen_solver_masks
            assign solver_masks[lane_assign_i*31 +: 31] = lane_mask[lane_assign_i];
        end
    endgenerate

    function [7:0] score_add;
        input [7:0] base;
        input [3:0] delta;
        begin
            if (base > 8'hff - {4'd0, delta})
                score_add = 8'hff;
            else
                score_add = base + {4'd0, delta};
        end
    endfunction

    function [3:0] dist_from_two;
        input [6:0] count;
        begin
            if (count == 7'd2)
                dist_from_two = 4'd0;
            else if (count < 7'd2)
                dist_from_two = 7'd2 - count;
            else if (count > 7'd9)
                dist_from_two = 4'd7;
            else
                dist_from_two = count - 7'd2;
        end
    endfunction

    function [3:0] fixed_base_score;
        input [3:0] count;
        begin
            if (count >= 4'd2)
                fixed_base_score = 4'd12;
            else if (count == 4'd1)
                fixed_base_score = 4'd5;
            else
                fixed_base_score = 4'd0;
        end
    endfunction

    function [3:0] adjacency_base_score;
        input [6:0] cow_count;
        input [6:0] adj_pairs;
        begin
            if (adj_pairs != 7'd0)
                adjacency_base_score = 4'd15;
            else if (cow_count >= 7'd12)
                adjacency_base_score = 4'd8;
            else if (cow_count >= 7'd8)
                adjacency_base_score = 4'd5;
            else if (cow_count >= 7'd4)
                adjacency_base_score = 4'd2;
            else
                adjacency_base_score = 4'd0;
        end
    endfunction

    always @(*) begin
        evaluated_witness_mask = 31'd0;
        for (eval_i = 0; eval_i < 10; eval_i = eval_i + 1) begin
            evaluated_witness_mask[eval_i] = (eval_row_count[eval_i] == 2);
            evaluated_witness_mask[eval_i + 10] = (eval_col_count[eval_i] == 2);
            evaluated_witness_mask[eval_i + 20] = (eval_area_count[eval_i] == 2);
        end
        evaluated_witness_mask[30] = eval_adjacency_ok;
    end

    always @(*) begin
        batch_any_unsat = 1'b0;
        batch_any_timeout = 1'b0;
        batch_first_unsat_mask = 31'd0;
        batch_unsat_found = 1'b0;
        for (batch_i = 0; batch_i < SOLVER_LANES; batch_i = batch_i + 1) begin
            if (lane_active[batch_i] && lane_unsat[batch_i]) begin
                batch_any_unsat = 1'b1;
                if (!batch_unsat_found) begin
                    batch_first_unsat_mask = lane_mask[batch_i];
                    batch_unsat_found = 1'b1;
                end
            end
            if (lane_active[batch_i] && lane_timeout[batch_i])
                batch_any_timeout = 1'b1;
        end
    end

    // Exact fast path result from the shared sequential board scanner.
    always @(*) begin
        singleton_conflicts = 31'd0;
        for (singleton_i = 0; singleton_i < 10; singleton_i = singleton_i + 1) begin
            if (eval_row_count[singleton_i] > 2)
                singleton_conflicts[singleton_i] = 1'b1;
            if (eval_col_count[singleton_i] > 2)
                singleton_conflicts[singleton_i + 10] = 1'b1;
            if (eval_area_count[singleton_i] > 2)
                singleton_conflicts[singleton_i + 20] = 1'b1;
        end
        singleton_conflicts[30] = !eval_adjacency_ok;

        singleton_mus = 31'd0;
        singleton_found = 1'b0;
        for (singleton_i = 0; singleton_i < 31; singleton_i = singleton_i + 1) begin
            if (!singleton_found && singleton_conflicts[singleton_i]) begin
                singleton_mus[singleton_i] = 1'b1;
                singleton_found = 1'b1;
            end
        end
    end

    // Build the current combination and its lexicographic successor using
    // positions in rule_order. rule_order remains fixed within each size.
    always @(*) begin
        current_mask = 31'd0;
        for (combo_i = 0; combo_i < 8; combo_i = combo_i + 1) begin
            if (combo_i < cur_size)
                current_mask[rule_order[ptr[combo_i]]] = 1'b1;
        end

        combo_done = 1'b1;
        combo_found = 1'b0;
        for (combo_i = 0; combo_i < 8; combo_i = combo_i + 1)
            next_ptr[combo_i] = ptr[combo_i];

        for (combo_i = 7; combo_i >= 0; combo_i = combo_i - 1) begin
            if (combo_i < cur_size && !combo_found) begin
                if (ptr[combo_i] < (31 - cur_size + combo_i)) begin
                    next_ptr[combo_i] = ptr[combo_i] + 1'b1;
                    for (combo_j = 0; combo_j < 8; combo_j = combo_j + 1) begin
                        if (combo_j > combo_i && combo_j < cur_size)
                            next_ptr[combo_j] = next_ptr[combo_j-1] + 1'b1;
                    end
                    combo_found = 1'b1;
                    combo_done = 1'b0;
                end
            end
        end

    end

    // A candidate is SAT if any cached witness satisfies every enabled rule.
    always @(*) begin
        candidate_pruned = 1'b0;
        for (cache_i = 0; cache_i < WITNESS_CACHE_SIZE; cache_i = cache_i + 1) begin
            if (witness_valid[cache_i] &&
                ((current_mask & ~witness_cache[cache_i]) == 31'd0))
                candidate_pruned = 1'b1;
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= S_IDLE;
            cur_size <= 4'd2;
            solver_start <= {SOLVER_LANES{1'b0}};
            final_mus <= 31'd0;
            mus_done <= 1'b0;
            mus_too_large <= 1'b0;
            mus_timeout <= 1'b0;
            lane_active <= {SOLVER_LANES{1'b0}};
            lane_done_seen <= {SOLVER_LANES{1'b0}};
            lane_unsat <= {SOLVER_LANES{1'b0}};
            lane_timeout <= {SOLVER_LANES{1'b0}};
            fill_count <= 4'd0;
            batch_count <= 5'd0;
            process_lane <= 4'd0;
            batch_is_last <= 1'b0;
            witness_valid <= {WITNESS_CACHE_SIZE{1'b0}};
            witness_write_ptr <= 4'd0;
            sort_index <= 6'd0;
            sort_pass <= 6'd0;
            eval_cell <= 7'd0;
            eval_row <= 4'd0;
            eval_col <= 4'd0;
            eval_cow_count <= 7'd0;
            eval_adj_pair_count <= 7'd0;
            eval_adjacency_ok <= 1'b1;

            for (reset_i = 0; reset_i < 31; reset_i = reset_i + 1) begin
                rule_order[reset_i] <= reset_i[4:0];
                rule_score[reset_i] <= 8'd0;
            end
            for (reset_i = 0; reset_i < 8; reset_i = reset_i + 1)
                ptr[reset_i] <= reset_i[4:0];
            for (reset_i = 0; reset_i < SOLVER_LANES; reset_i = reset_i + 1) begin
                lane_mask[reset_i] <= 31'd0;
                lane_solution[reset_i] <= 100'd0;
            end
            for (reset_i = 0; reset_i < WITNESS_CACHE_SIZE; reset_i = reset_i + 1)
                witness_cache[reset_i] <= 31'd0;
        end else begin
            solver_start <= {SOLVER_LANES{1'b0}};

            case (state)
                S_IDLE: begin
                    mus_done <= 1'b0;
                    mus_too_large <= 1'b0;
                    mus_timeout <= 1'b0;
                    final_mus <= 31'd0;

                    if (start_mus) begin
                        witness_valid <= {WITNESS_CACHE_SIZE{1'b0}};
                        witness_write_ptr <= 4'd0;
                        for (reset_i = 0; reset_i < 31; reset_i = reset_i + 1) begin
                            rule_order[reset_i] <= reset_i[4:0];
                            rule_score[reset_i] <= 8'd0;
                        end

                        state <= S_SINGLE_CLEAR;
                    end
                end

                S_SINGLE_CLEAR: begin
                    for (reset_i = 0; reset_i < 10; reset_i = reset_i + 1) begin
                        eval_row_count[reset_i] <= 4'd0;
                        eval_col_count[reset_i] <= 4'd0;
                    end
                    for (reset_i = 0; reset_i < 16; reset_i = reset_i + 1)
                        eval_area_count[reset_i] <= 7'd0;
                    eval_cell <= 7'd0;
                    eval_row <= 4'd0;
                    eval_col <= 4'd0;
                    eval_cow_count <= 7'd0;
                    eval_adj_pair_count <= 7'd0;
                    eval_adjacency_ok <= 1'b1;
                    state <= S_SINGLE_SCAN;
                end

                S_SINGLE_SCAN: begin
                    if (player_board[eval_cell]) begin
                        eval_row_count[eval_row] <= eval_row_count[eval_row] + 1'b1;
                        eval_col_count[eval_col] <= eval_col_count[eval_col] + 1'b1;
                        eval_area_count[eval_area_id] <= eval_area_count[eval_area_id] + 1'b1;
                        eval_cow_count <= eval_cow_count + 1'b1;

                        if ((eval_row > 0 && player_board[eval_up_idx]) ||
                            (eval_col > 0 && player_board[eval_left_idx]) ||
                            (eval_row > 0 && eval_col > 0 && player_board[eval_up_left_idx]) ||
                            (eval_row > 0 && eval_col < 9 && player_board[eval_up_right_idx])) begin
                            eval_adjacency_ok <= 1'b0;
                            eval_adj_pair_count <= eval_adj_pair_count + 1'b1;
                        end
                    end

                    if (eval_cell == 7'd99) begin
                        state <= S_SINGLE_CHECK;
                    end else begin
                        eval_cell <= eval_cell + 1'b1;
                        if (eval_col == 4'd9) begin
                            eval_col <= 4'd0;
                            eval_row <= eval_row + 1'b1;
                        end else begin
                            eval_col <= eval_col + 1'b1;
                        end
                    end
                end

                S_SINGLE_CHECK: begin
                    if (singleton_found) begin
                        final_mus <= singleton_mus;
                        state <= S_DONE;
                    end else begin
                        for (score_i = 0; score_i < 10; score_i = score_i + 1) begin
                            rule_score[score_i] <= fixed_base_score(eval_row_count[score_i]);
                            rule_score[score_i + 10] <= fixed_base_score(eval_col_count[score_i]);
                            rule_score[score_i + 20] <= fixed_base_score(eval_area_count[score_i][3:0]);
                        end
                        rule_score[30] <= adjacency_base_score(eval_cow_count, eval_adj_pair_count);
                        state <= S_PRECHECK;
                    end
                end

                S_PRECHECK: begin
                    lane_mask[0] <= 31'h7fffffff;
                    lane_active <= {{(SOLVER_LANES-1){1'b0}}, 1'b1};
                    lane_done_seen <= {SOLVER_LANES{1'b0}};
                    solver_start <= {{(SOLVER_LANES-1){1'b0}}, 1'b1};
                    state <= S_PRECHECK_WAIT;
                end

                S_PRECHECK_WAIT: begin
                    if (solver_done[0]) begin
                        if (solver_timed_out[0]) begin
                            mus_timeout <= 1'b1;
                            state <= S_DONE;
                        end else if (!solver_is_unsat[0]) begin
                            // The player's board is extendable under all rules.
                            state <= S_DONE;
                        end else begin
                            cur_size <= 4'd2;
                            for (reset_i = 0; reset_i < 8; reset_i = reset_i + 1)
                                ptr[reset_i] <= reset_i[4:0];
                            lane_active <= {SOLVER_LANES{1'b0}};
                            fill_count <= 4'd0;
                            state <= S_FILL_BATCH;
                        end
                    end
                end

                S_FILL_BATCH: begin
                    if (candidate_pruned) begin
                        if (combo_done) begin
                            if (fill_count == 0) begin
                                if (cur_size == MAX_SIZE_MUS) begin
                                    mus_too_large <= 1'b1;
                                    state <= S_DONE;
                                end else begin
                                    sort_index <= 6'd0;
                                    sort_pass <= 6'd0;
                                    state <= S_SORT_RULES;
                                end
                            end else begin
                                solver_start <= lane_active;
                                batch_count <= fill_count;
                                batch_is_last <= 1'b1;
                                lane_done_seen <= {SOLVER_LANES{1'b0}};
                                lane_unsat <= {SOLVER_LANES{1'b0}};
                                lane_timeout <= {SOLVER_LANES{1'b0}};
                                state <= S_WAIT_BATCH;
                            end
                        end else begin
                            for (reset_i = 0; reset_i < 8; reset_i = reset_i + 1)
                                ptr[reset_i] <= next_ptr[reset_i];
                        end
                    end else begin
                        lane_mask[fill_count] <= current_mask;
                        lane_active[fill_count] <= 1'b1;

                        if (!combo_done) begin
                            for (reset_i = 0; reset_i < 8; reset_i = reset_i + 1)
                                ptr[reset_i] <= next_ptr[reset_i];
                        end

                        if (fill_count == SOLVER_LANES - 1 || combo_done) begin
                            solver_start <= lane_active | ({{(SOLVER_LANES-1){1'b0}}, 1'b1} << fill_count);
                            batch_count <= {1'b0, fill_count} + 5'd1;
                            batch_is_last <= combo_done;
                            lane_done_seen <= {SOLVER_LANES{1'b0}};
                            lane_unsat <= {SOLVER_LANES{1'b0}};
                            lane_timeout <= {SOLVER_LANES{1'b0}};
                            state <= S_WAIT_BATCH;
                        end else begin
                            fill_count <= fill_count + 1'b1;
                        end
                    end
                end

                S_WAIT_BATCH: begin
                    for (reset_i = 0; reset_i < SOLVER_LANES; reset_i = reset_i + 1) begin
                        if (lane_active[reset_i] && solver_done[reset_i] && !lane_done_seen[reset_i]) begin
                            lane_done_seen[reset_i] <= 1'b1;
                            lane_unsat[reset_i] <= solver_is_unsat[reset_i];
                            lane_timeout[reset_i] <= solver_timed_out[reset_i];
                            lane_solution[reset_i] <= solver_solutions[reset_i * 100 +: 100];
                        end
                    end

                    if ((lane_done_seen | (solver_done & lane_active)) == lane_active) begin
                        process_lane <= 4'd0;
                        state <= S_PROCESS_BATCH;
                    end
                end

                S_PROCESS_BATCH: begin
                    if (batch_any_unsat) begin
                        final_mus <= batch_first_unsat_mask;
                        state <= S_DONE;
                    end else if (batch_any_timeout) begin
                        mus_timeout <= 1'b1;
                        final_mus <= 31'd0;
                        state <= S_DONE;
                    end else begin
                        state <= S_EVAL_CLEAR;
                    end
                end

                S_EVAL_CLEAR: begin
                    for (reset_i = 0; reset_i < 10; reset_i = reset_i + 1) begin
                        eval_row_count[reset_i] <= 4'd0;
                        eval_col_count[reset_i] <= 4'd0;
                    end
                    for (reset_i = 0; reset_i < 16; reset_i = reset_i + 1)
                        eval_area_count[reset_i] <= 7'd0;
                    eval_cell <= 7'd0;
                    eval_row <= 4'd0;
                    eval_col <= 4'd0;
                    eval_cow_count <= 7'd0;
                    eval_adj_pair_count <= 7'd0;
                    eval_adjacency_ok <= 1'b1;
                    state <= S_EVAL_SCAN;
                end

                S_EVAL_SCAN: begin
                    if (lane_solution[process_lane][eval_cell]) begin
                        eval_row_count[eval_row] <= eval_row_count[eval_row] + 1'b1;
                        eval_col_count[eval_col] <= eval_col_count[eval_col] + 1'b1;
                        eval_area_count[eval_area_id] <= eval_area_count[eval_area_id] + 1'b1;
                        eval_cow_count <= eval_cow_count + 1'b1;

                        if ((eval_row > 0 && lane_solution[process_lane][eval_up_idx]) ||
                            (eval_col > 0 && lane_solution[process_lane][eval_left_idx]) ||
                            (eval_row > 0 && eval_col > 0 && lane_solution[process_lane][eval_up_left_idx]) ||
                            (eval_row > 0 && eval_col < 9 && lane_solution[process_lane][eval_up_right_idx])) begin
                            eval_adjacency_ok <= 1'b0;
                            eval_adj_pair_count <= eval_adj_pair_count + 1'b1;
                        end
                    end

                    if (eval_cell == 7'd99) begin
                        state <= S_EVAL_STORE;
                    end else begin
                        eval_cell <= eval_cell + 1'b1;
                        if (eval_col == 4'd9) begin
                            eval_col <= 4'd0;
                            eval_row <= eval_row + 1'b1;
                        end else begin
                            eval_col <= eval_col + 1'b1;
                        end
                    end
                end

                S_EVAL_STORE: begin
                    witness_cache[witness_write_ptr] <= evaluated_witness_mask;
                    witness_valid[witness_write_ptr] <= 1'b1;
                    if (witness_write_ptr == WITNESS_CACHE_SIZE - 1)
                        witness_write_ptr <= 4'd0;
                    else
                        witness_write_ptr <= witness_write_ptr + 1'b1;

                    for (score_i = 0; score_i < 10; score_i = score_i + 1) begin
                        rule_score[score_i] <= score_add(rule_score[score_i],
                            dist_from_two({3'd0, eval_row_count[score_i]}));
                        rule_score[score_i + 10] <= score_add(rule_score[score_i + 10],
                            dist_from_two({3'd0, eval_col_count[score_i]}));
                        rule_score[score_i + 20] <= score_add(rule_score[score_i + 20],
                            dist_from_two(eval_area_count[score_i]));
                    end
                    if (!eval_adjacency_ok)
                        rule_score[30] <= score_add(rule_score[30],
                            (eval_adj_pair_count > 7'd4) ? 4'd4 : eval_adj_pair_count[3:0]);

                    if ({1'b0, process_lane} + 5'd1 >= batch_count) begin
                        lane_active <= {SOLVER_LANES{1'b0}};
                        fill_count <= 4'd0;
                        if (batch_is_last) begin
                            if (cur_size == MAX_SIZE_MUS) begin
                                mus_too_large <= 1'b1;
                                state <= S_DONE;
                            end else begin
                                sort_index <= 6'd0;
                                sort_pass <= 6'd0;
                                state <= S_SORT_RULES;
                            end
                        end else begin
                            state <= S_FILL_BATCH;
                        end
                    end else begin
                        process_lane <= process_lane + 1'b1;
                        state <= S_EVAL_CLEAR;
                    end
                end

                S_SORT_RULES: begin
                    if (rule_score[rule_order[sort_index]] <
                        rule_score[rule_order[sort_index + 1]]) begin
                        rule_order[sort_index] <= rule_order[sort_index + 1];
                        rule_order[sort_index + 1] <= rule_order[sort_index];
                    end

                    if (sort_index == 6'd29) begin
                        sort_index <= 6'd0;
                        if (sort_pass == 6'd30) begin
                            cur_size <= cur_size + 1'b1;
                            for (reset_i = 0; reset_i < 8; reset_i = reset_i + 1)
                                ptr[reset_i] <= reset_i[4:0];
                            lane_active <= {SOLVER_LANES{1'b0}};
                            fill_count <= 4'd0;
                            state <= S_FILL_BATCH;
                        end else begin
                            sort_pass <= sort_pass + 1'b1;
                        end
                    end else begin
                        sort_index <= sort_index + 1'b1;
                    end
                end

                S_DONE: begin
                    mus_done <= 1'b1;
                    solver_start <= {SOLVER_LANES{1'b0}};
                    if (!start_mus)
                        state <= S_IDLE;
                end

                default: state <= S_IDLE;
            endcase
        end
    end

endmodule
