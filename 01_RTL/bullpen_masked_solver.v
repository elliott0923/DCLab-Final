// ============================================================================
// Module      : MaskedBullpenSolver
// Description : SAT/UNSAT solver for a masked Bullpen rule set.
//               MUS acceleration lives here because mus_finding.v launches many
//               masked solvers. This version keeps the original DFS semantics,
//               but visits constrained rows/columns first with a small 10x10
//               row/column ordering table instead of a costly 100-cell sorter.
// ============================================================================

module MaskedBullpenSolver #(
    parameter [31:0] MAX_SEARCH_CYCLES = 32'd50_000_000
)(
    input wire                 clk,
    input wire                 rst_n,
    input wire                 start,
    input wire [30:0]          rule_mask,
    input wire [4*10*10 - 1:0] area_map_in,
    input wire [99:0]          player_cows,
    output reg                 unsat_flag,
    output reg                 timeout_flag,
    output reg [99:0]          solution_board,
    output reg                 done
);

    localparam S_IDLE       = 3'd0,
               S_CLEAR      = 3'd1,
               S_PRECALC    = 3'd2,
               S_ORDER      = 3'd3,
               S_DFS        = 3'd4,
               S_DFS_RETRY  = 3'd5,
               S_DONE       = 3'd6;

    reg [2:0] state;

    reg [1:0] row_fixed [0:9], col_fixed [0:9], area_fixed [0:9];
    reg [1:0] row_guess [0:9], col_guess [0:9], area_guess [0:9];
    reg [1:0] row_cnt [0:9], col_cnt [0:9], area_cnt [0:9];

    reg [3:0] row_remaining [0:9], col_remaining [0:9];
    reg [6:0] area_remaining [0:9], area_total [0:9];

    reg [99:0] board;
    reg [1:0]  state_mem [0:99]; // 00 untried, 01 cow tried, 10 empty tried, 11 fixed cow

    reg [3:0] row_order [0:9], col_order [0:9];
    reg [9:0] row_order_used, col_order_used;

    reg [6:0] pos;
    reg [3:0] row_pos, col_pos;
    reg [6:0] precalc_idx;
    reg [3:0] r_pre, c_pre;
    reg [31:0] timeout_cnt;
    reg        dir;
    reg        init_unsat;

    reg [1:0] order_phase; // 0 row fixed, 1 row rest, 2 col fixed, 3 col rest
    reg [3:0] order_scan;
    reg [3:0] order_write;

    function [6:0] make_cell;
        input [3:0] row;
        input [3:0] col;
        begin
            case (row)
                4'd0: make_cell = {3'd0, col};
                4'd1: make_cell = 7'd10 + {3'd0, col};
                4'd2: make_cell = 7'd20 + {3'd0, col};
                4'd3: make_cell = 7'd30 + {3'd0, col};
                4'd4: make_cell = 7'd40 + {3'd0, col};
                4'd5: make_cell = 7'd50 + {3'd0, col};
                4'd6: make_cell = 7'd60 + {3'd0, col};
                4'd7: make_cell = 7'd70 + {3'd0, col};
                4'd8: make_cell = 7'd80 + {3'd0, col};
                default: make_cell = 7'd90 + {3'd0, col};
            endcase
        end
    endfunction

    wire [3:0] map [0:99];
    genvar g;
    generate
        for (g = 0; g < 100; g = g + 1) begin : gen_map
            assign map[g] = area_map_in[g*4 +: 4];
        end
    endgenerate

    wire [3:0] a_pre = map[precalc_idx];
    wire pre_adj_conflict =
        (r_pre > 0             && player_cows[precalc_idx-10]) ||
        (c_pre > 0             && player_cows[precalc_idx-1])  ||
        (r_pre > 0 && c_pre >0 && player_cows[precalc_idx-11]) ||
        (r_pre > 0 && c_pre <9 && player_cows[precalc_idx-9]);

    wire order_take =
        (order_phase == 2'd0) ? (!row_order_used[order_scan] &&
                                 rule_mask[order_scan] &&
                                 row_fixed[order_scan] != 2'd0) :
        (order_phase == 2'd1) ? (!row_order_used[order_scan]) :
        (order_phase == 2'd2) ? (!col_order_used[order_scan] &&
                                 rule_mask[10 + order_scan] &&
                                 col_fixed[order_scan] != 2'd0) :
                                (!col_order_used[order_scan]);

    wire [3:0] r = row_order[row_pos];
    wire [3:0] c = col_order[col_pos];
    wire [6:0] cur_cell = make_cell(r, c);
    wire [3:0] a = map[cur_cell];

    wire row_en  = rule_mask[r];
    wire col_en  = rule_mask[10 + c];
    wire area_en = rule_mask[20 + a];
    wire adj_en  = rule_mask[30];

    wire capacity_ok = (!row_en  || ({2'b0, row_guess[r]} + {2'b0, row_fixed[r]} < 4'd2)) &&
                       (!col_en  || ({2'b0, col_guess[c]} + {2'b0, col_fixed[c]} < 4'd2)) &&
                       (!area_en || ({2'b0, area_guess[a]} + {2'b0, area_fixed[a]} < 4'd2));

    wire adj_conflict =
        (r > 0             && board[cur_cell-10]) ||
        (r < 9             && board[cur_cell+10]) ||
        (c > 0             && board[cur_cell-1])  ||
        (c < 9             && board[cur_cell+1])  ||
        (r > 0 && c > 0    && board[cur_cell-11]) ||
        (r > 0 && c < 9    && board[cur_cell-9])  ||
        (r < 9 && c > 0    && board[cur_cell+9])  ||
        (r < 9 && c < 9    && board[cur_cell+11]);

    wire cell_needs_cow = row_en | col_en | area_en;
    wire can_cow = capacity_ok && (!adj_en || !adj_conflict) && cell_needs_cow;

    wire [3:0] rem_r_after_empty = row_remaining[r] - 4'd1;
    wire [3:0] rem_c_after_empty = col_remaining[c] - 4'd1;
    wire [6:0] rem_a_after_empty = area_remaining[a] - 7'd1;

    wire can_empty = (!row_en  || ({2'b0, row_cnt[r]} + {2'b0, rem_r_after_empty} >= 4'd2)) &&
                     (!col_en  || ({2'b0, col_cnt[c]} + {2'b0, rem_c_after_empty} >= 4'd2)) &&
                     (!area_en || ({5'd0, area_cnt[a]} + rem_a_after_empty >= 7'd2));

    integer i;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= S_IDLE;
            done <= 1'b0;
            unsat_flag <= 1'b0;
            timeout_flag <= 1'b0;
            solution_board <= 100'd0;
            pos <= 7'd0;
            row_pos <= 4'd0;
            col_pos <= 4'd0;
        end else begin
            case (state)
                S_IDLE: begin
                    done <= 1'b0;
                    if (start)
                        state <= S_CLEAR;
                end

                S_CLEAR: begin
                    for (i = 0; i < 10; i = i + 1) begin
                        row_fixed[i] <= 2'd0; col_fixed[i] <= 2'd0; area_fixed[i] <= 2'd0;
                        row_guess[i] <= 2'd0; col_guess[i] <= 2'd0; area_guess[i] <= 2'd0;
                        row_cnt[i] <= 2'd0;   col_cnt[i] <= 2'd0;   area_cnt[i] <= 2'd0;
                        row_remaining[i] <= 4'd10;
                        col_remaining[i] <= 4'd10;
                        area_remaining[i] <= 7'd0;
                        area_total[i] <= 7'd0;
                        row_order[i] <= i[3:0];
                        col_order[i] <= i[3:0];
                    end
                    for (i = 0; i < 100; i = i + 1)
                        state_mem[i] <= 2'b00;

                    board <= player_cows;
                    row_order_used <= 10'd0;
                    col_order_used <= 10'd0;
                    pos <= 7'd0;
                    row_pos <= 4'd0;
                    col_pos <= 4'd0;
                    precalc_idx <= 7'd0;
                    r_pre <= 4'd0;
                    c_pre <= 4'd0;
                    timeout_cnt <= 32'd0;
                    timeout_flag <= 1'b0;
                    unsat_flag <= 1'b0;
                    dir <= 1'b0;
                    init_unsat <= 1'b0;
                    order_phase <= 2'd0;
                    order_scan <= 4'd0;
                    order_write <= 4'd0;
                    state <= S_PRECALC;
                end

                S_PRECALC: begin
                    if (precalc_idx == 7'd100) begin
                        for (i = 0; i < 10; i = i + 1)
                            area_remaining[i] <= area_total[i];

                        if (init_unsat) begin
                            unsat_flag <= 1'b1;
                            timeout_flag <= 1'b0;
                            solution_board <= board;
                            state <= S_DONE;
                        end else begin
                            order_phase <= 2'd0;
                            order_scan <= 4'd0;
                            order_write <= 4'd0;
                            state <= S_ORDER;
                        end
                    end else begin
                        area_total[a_pre] <= area_total[a_pre] + 7'd1;

                        if (player_cows[precalc_idx]) begin
                            row_fixed[r_pre] <= row_fixed[r_pre] + 2'd1;
                            col_fixed[c_pre] <= col_fixed[c_pre] + 2'd1;
                            area_fixed[a_pre] <= area_fixed[a_pre] + 2'd1;
                            state_mem[precalc_idx] <= 2'b11;

                            if (rule_mask[r_pre]      && row_fixed[r_pre] >= 2'd2) init_unsat <= 1'b1;
                            if (rule_mask[10 + c_pre] && col_fixed[c_pre] >= 2'd2) init_unsat <= 1'b1;
                            if (rule_mask[20 + a_pre] && area_fixed[a_pre] >= 2'd2) init_unsat <= 1'b1;
                            if (rule_mask[30]         && pre_adj_conflict) init_unsat <= 1'b1;
                        end

                        precalc_idx <= precalc_idx + 7'd1;
                        if (c_pre == 4'd9) begin
                            r_pre <= r_pre + 4'd1;
                            c_pre <= 4'd0;
                        end else begin
                            c_pre <= c_pre + 4'd1;
                        end
                    end
                end

                S_ORDER: begin
                    if (order_take) begin
                        if (order_phase[1] == 1'b0) begin
                            row_order[order_write] <= order_scan;
                            row_order_used[order_scan] <= 1'b1;
                        end else begin
                            col_order[order_write] <= order_scan;
                            col_order_used[order_scan] <= 1'b1;
                        end
                        order_write <= order_write + 4'd1;
                    end

                    if (order_scan == 4'd9) begin
                        if (order_phase == 2'd3) begin
                            pos <= 7'd0;
                            row_pos <= 4'd0;
                            col_pos <= 4'd0;
                            dir <= 1'b0;
                            state <= S_DFS;
                        end else begin
                            order_phase <= order_phase + 2'd1;
                            order_scan <= 4'd0;
                            order_write <= (order_phase == 2'd1) ? 4'd0 : order_write;
                        end
                    end else begin
                        order_scan <= order_scan + 4'd1;
                    end
                end

                S_DFS: begin
                    timeout_cnt <= timeout_cnt + 32'd1;
                    if (timeout_cnt >= MAX_SEARCH_CYCLES - 32'd1) begin
                        unsat_flag <= 1'b0;
                        timeout_flag <= 1'b1;
                        solution_board <= board;
                        state <= S_DONE;
                    end else if (pos == 7'd100) begin
                        unsat_flag <= 1'b0;
                        timeout_flag <= 1'b0;
                        solution_board <= board;
                        state <= S_DONE;
                    end else if (pos == 7'd127) begin
                        unsat_flag <= 1'b1;
                        timeout_flag <= 1'b0;
                        solution_board <= board;
                        state <= S_DONE;
                    end else if (state_mem[cur_cell] == 2'b11) begin
                        if (!dir) begin
                            if (adj_en && adj_conflict) begin
                                dir <= 1'b1;
                                pos <= (pos == 7'd0) ? 7'd127 : pos - 7'd1;
                                if (pos == 7'd0) begin row_pos <= 4'd0; col_pos <= 4'd0; end
                                else if (col_pos == 4'd0) begin row_pos <= row_pos - 4'd1; col_pos <= 4'd9; end
                                else col_pos <= col_pos - 4'd1;
                            end else begin
                                row_cnt[r] <= row_cnt[r] + 2'd1;
                                col_cnt[c] <= col_cnt[c] + 2'd1;
                                area_cnt[a] <= area_cnt[a] + 2'd1;
                                row_remaining[r] <= row_remaining[r] - 4'd1;
                                col_remaining[c] <= col_remaining[c] - 4'd1;
                                area_remaining[a] <= area_remaining[a] - 7'd1;
                                pos <= pos + 7'd1;
                                if (col_pos == 4'd9) begin row_pos <= row_pos + 4'd1; col_pos <= 4'd0; end
                                else col_pos <= col_pos + 4'd1;
                            end
                        end else begin
                            row_cnt[r] <= row_cnt[r] - 2'd1;
                            col_cnt[c] <= col_cnt[c] - 2'd1;
                            area_cnt[a] <= area_cnt[a] - 2'd1;
                            row_remaining[r] <= row_remaining[r] + 4'd1;
                            col_remaining[c] <= col_remaining[c] + 4'd1;
                            area_remaining[a] <= area_remaining[a] + 7'd1;
                            pos <= (pos == 7'd0) ? 7'd127 : pos - 7'd1;
                            if (pos == 7'd0) begin row_pos <= 4'd0; col_pos <= 4'd0; end
                            else if (col_pos == 4'd0) begin row_pos <= row_pos - 4'd1; col_pos <= 4'd9; end
                            else col_pos <= col_pos - 4'd1;
                        end
                    end else begin
                        case (state_mem[cur_cell])
                            2'b00: begin
                                if (can_cow) begin
                                    board[cur_cell] <= 1'b1;
                                    row_cnt[r] <= row_cnt[r] + 2'd1;
                                    col_cnt[c] <= col_cnt[c] + 2'd1;
                                    area_cnt[a] <= area_cnt[a] + 2'd1;
                                    row_guess[r] <= row_guess[r] + 2'd1;
                                    col_guess[c] <= col_guess[c] + 2'd1;
                                    area_guess[a] <= area_guess[a] + 2'd1;
                                    row_remaining[r] <= row_remaining[r] - 4'd1;
                                    col_remaining[c] <= col_remaining[c] - 4'd1;
                                    area_remaining[a] <= area_remaining[a] - 7'd1;
                                    state_mem[cur_cell] <= 2'b01;
                                    dir <= 1'b0;
                                    pos <= pos + 7'd1;
                                    if (col_pos == 4'd9) begin row_pos <= row_pos + 4'd1; col_pos <= 4'd0; end
                                    else col_pos <= col_pos + 4'd1;
                                end else if (can_empty) begin
                                    board[cur_cell] <= 1'b0;
                                    row_remaining[r] <= row_remaining[r] - 4'd1;
                                    col_remaining[c] <= col_remaining[c] - 4'd1;
                                    area_remaining[a] <= area_remaining[a] - 7'd1;
                                    state_mem[cur_cell] <= 2'b10;
                                    dir <= 1'b0;
                                    pos <= pos + 7'd1;
                                    if (col_pos == 4'd9) begin row_pos <= row_pos + 4'd1; col_pos <= 4'd0; end
                                    else col_pos <= col_pos + 4'd1;
                                end else begin
                                    dir <= 1'b1;
                                    pos <= (pos == 7'd0) ? 7'd127 : pos - 7'd1;
                                    if (pos == 7'd0) begin row_pos <= 4'd0; col_pos <= 4'd0; end
                                    else if (col_pos == 4'd0) begin row_pos <= row_pos - 4'd1; col_pos <= 4'd9; end
                                    else col_pos <= col_pos - 4'd1;
                                end
                            end

                            2'b01: begin
                                board[cur_cell] <= 1'b0;
                                row_cnt[r] <= row_cnt[r] - 2'd1;
                                col_cnt[c] <= col_cnt[c] - 2'd1;
                                area_cnt[a] <= area_cnt[a] - 2'd1;
                                row_guess[r] <= row_guess[r] - 2'd1;
                                col_guess[c] <= col_guess[c] - 2'd1;
                                area_guess[a] <= area_guess[a] - 2'd1;
                                row_remaining[r] <= row_remaining[r] + 4'd1;
                                col_remaining[c] <= col_remaining[c] + 4'd1;
                                area_remaining[a] <= area_remaining[a] + 7'd1;
                                state <= S_DFS_RETRY;
                            end

                            2'b10: begin
                                row_remaining[r] <= row_remaining[r] + 4'd1;
                                col_remaining[c] <= col_remaining[c] + 4'd1;
                                area_remaining[a] <= area_remaining[a] + 7'd1;
                                state_mem[cur_cell] <= 2'b00;
                                dir <= 1'b1;
                                pos <= (pos == 7'd0) ? 7'd127 : pos - 7'd1;
                                if (pos == 7'd0) begin row_pos <= 4'd0; col_pos <= 4'd0; end
                                else if (col_pos == 4'd0) begin row_pos <= row_pos - 4'd1; col_pos <= 4'd9; end
                                else col_pos <= col_pos - 4'd1;
                            end

                            default: begin
                                state <= S_DFS;
                            end
                        endcase
                    end
                end

                S_DFS_RETRY: begin
                    timeout_cnt <= timeout_cnt + 32'd1;
                    if (can_empty) begin
                        board[cur_cell] <= 1'b0;
                        row_remaining[r] <= row_remaining[r] - 4'd1;
                        col_remaining[c] <= col_remaining[c] - 4'd1;
                        area_remaining[a] <= area_remaining[a] - 7'd1;
                        state_mem[cur_cell] <= 2'b10;
                        dir <= 1'b0;
                        pos <= pos + 7'd1;
                        if (col_pos == 4'd9) begin row_pos <= row_pos + 4'd1; col_pos <= 4'd0; end
                        else col_pos <= col_pos + 4'd1;
                    end else begin
                        state_mem[cur_cell] <= 2'b00;
                        dir <= 1'b1;
                        pos <= (pos == 7'd0) ? 7'd127 : pos - 7'd1;
                        if (pos == 7'd0) begin row_pos <= 4'd0; col_pos <= 4'd0; end
                        else if (col_pos == 4'd0) begin row_pos <= row_pos - 4'd1; col_pos <= 4'd9; end
                        else col_pos <= col_pos - 4'd1;
                    end
                    state <= S_DFS;
                end

                S_DONE: begin
                    done <= 1'b1;
                    if (!start)
                        state <= S_IDLE;
                end

                default: begin
                    state <= S_IDLE;
                end
            endcase
        end
    end

endmodule
