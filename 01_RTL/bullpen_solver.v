// ============================================================================
// Module      : MaskedBullpenSolver
// Description : 具備「預掃描」與「Guess-Zero-First (反向猜測)」的硬體 DFS
// ============================================================================

module MaskedBullpenSolver(
    input wire                 clk,
    input wire                 rst_n,
    input wire                 start,          
    input wire [30:0]          rule_mask,      
    input wire [4*10*10 - 1:0] area_map_in,    
    input wire [99:0]          player_cows,    
    output reg                 unsat_flag,     
    output reg                 done            
);

    localparam S_IDLE       = 3'd0,
               S_CLEAR      = 3'd1,
               S_PRECALC    = 3'd2,
               S_DFS        = 3'd3,
               S_DONE       = 3'd4; // 減少了一個狀態！

    reg [2:0] state;

    // 雙軌計數器系統 (分離玩家固定與 DFS 猜測)
    reg [1:0] row_fixed [0:9], col_fixed [0:9], area_fixed [0:9];     
    reg [1:0] row_guess [0:9], col_guess [0:9], area_guess [0:9];     
    reg [1:0] row_cnt [0:9], col_cnt [0:9], area_cnt [0:9];           
    
    reg [6:0] area_visited [0:9];
    reg [6:0] area_total [0:9];

    reg [99:0] board;                
    // 狀態定義更改：00=未處理, 10=試過空(0), 01=試過牛(1), 11=玩家固定
    reg [1:0]  state_mem [0:99];     
    
    reg [6:0]  idx;                  
    reg [3:0]  r, c;                 
    reg [6:0]  precalc_idx;
    reg [3:0]  r_pre, c_pre;
    reg [19:0] timeout_cnt;          
    reg        dir;                  // 0=前進(Forward), 1=回溯(Backward)
    reg        init_unsat;           

    wire [3:0] map [0:99];
    genvar g;
    generate
        for (g = 0; g < 100; g = g + 1) begin : gen_map
            assign map[g] = area_map_in[g*4 +: 4];
        end
    endgenerate

    // ==========================================
    // 預掃描衝突偵測
    // ==========================================
    wire [3:0] a_pre = map[precalc_idx];
    wire pre_adj_conflict = 
        (r_pre > 0             && player_cows[precalc_idx-10]) ||
        (c_pre > 0             && player_cows[precalc_idx-1])  ||
        (r_pre > 0 && c_pre >0 && player_cows[precalc_idx-11]) ||
        (r_pre > 0 && c_pre <9 && player_cows[precalc_idx-9]);

    // ==========================================
    // 遮罩與條件邏輯
    // ==========================================
    wire [3:0] a = map[idx]; 

    wire row_en  = rule_mask[r];           
    wire col_en  = rule_mask[10 + c];      
    wire area_en = rule_mask[20 + a];      
    wire adj_en  = rule_mask[30];          

    // 容量檢查
    wire capacity_ok = (!row_en  || ({2'b0, row_guess[r]} + {2'b0, row_fixed[r]} < 4'd2)) && 
                       (!col_en  || ({2'b0, col_guess[c]} + {2'b0, col_fixed[c]} < 4'd2)) && 
                       (!area_en || ({2'b0, area_guess[a]} + {2'b0, area_fixed[a]} < 4'd2));

    wire adj_conflict = (r > 0           && board[idx-10]) ||
                        (c > 0           && board[idx-1])  ||
                        (r > 0 && c > 0  && board[idx-11]) ||
                        (r > 0 && c < 9  && board[idx-9]);
                        
    wire can_cow = capacity_ok && (!adj_en || !adj_conflict);

    // 致命剪枝 (Liveness)
    wire [3:0] rem_r = 4'd9 - c;
    wire [3:0] rem_c = 4'd9 - r;
    wire [6:0] rem_a = area_total[a] - area_visited[a] - 7'd1;
    
    wire can_empty = (!row_en  || ({2'b0, row_cnt[r]} + rem_r >= 4'd2)) &&
                     (!col_en  || ({2'b0, col_cnt[c]} + rem_c >= 4'd2)) &&
                     (!area_en || ({5'd0, area_cnt[a]} + rem_a >= 7'd2));

    // ==========================================
    // 核心 FSM
    // ==========================================
    integer i;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= S_IDLE;
            done <= 1'b0; unsat_flag <= 1'b0;
            idx <= 0; r <= 0; c <= 0;
        end else begin
            case (state)
                S_IDLE: begin
                    done <= 1'b0;
                    if (start) state <= S_CLEAR;
                end
                
                S_CLEAR: begin
                    for (i = 0; i < 10; i = i + 1) begin
                        row_fixed[i] <= 0; col_fixed[i] <= 0; area_fixed[i] <= 0;
                        row_guess[i] <= 0; col_guess[i] <= 0; area_guess[i] <= 0;
                        row_cnt[i] <= 0;   col_cnt[i] <= 0;   area_cnt[i] <= 0;
                        area_visited[i] <= 0; area_total[i] <= 0;
                    end
                    for (i = 0; i < 100; i = i + 1) state_mem[i] <= 2'b00;
                    
                    board <= player_cows; 
                    idx <= 0; r <= 0; c <= 0;
                    precalc_idx <= 0; r_pre <= 0; c_pre <= 0;
                    timeout_cnt <= 0; dir <= 0; init_unsat <= 0;
                    state <= S_PRECALC;
                end
                
                S_PRECALC: begin
                    if (precalc_idx == 7'd100) begin
                        if (init_unsat) begin
                            unsat_flag <= 1'b1;  
                            state <= S_DONE;
                        end else begin
                            state <= S_DFS;
                        end
                    end else begin
                        area_total[a_pre] <= area_total[a_pre] + 7'd1;
                        if (player_cows[precalc_idx]) begin
                            row_fixed[r_pre] <= row_fixed[r_pre] + 1;
                            col_fixed[c_pre] <= col_fixed[c_pre] + 1;
                            area_fixed[a_pre] <= area_fixed[a_pre] + 1;
                            state_mem[precalc_idx] <= 2'b11; 
                            
                            if (rule_mask[r_pre]      && row_fixed[r_pre] >= 2) init_unsat <= 1'b1;
                            if (rule_mask[10 + c_pre] && col_fixed[c_pre] >= 2) init_unsat <= 1'b1;
                            if (rule_mask[20 + a_pre] && area_fixed[a_pre] >= 2) init_unsat <= 1'b1;
                            if (rule_mask[30]         && pre_adj_conflict)       init_unsat <= 1'b1;
                        end
                        
                        precalc_idx <= precalc_idx + 7'd1;
                        if (c_pre == 9) begin r_pre <= r_pre + 1; c_pre <= 0; end
                        else c_pre <= c_pre + 1;
                    end
                end
                
                S_DFS: begin
                    timeout_cnt <= timeout_cnt + 20'd1; 
                    
                    if (timeout_cnt > 20'd100_000) begin
                        unsat_flag <= 1'b1; 
                        state <= S_DONE;
                    end else if (idx == 7'd100) begin
                        unsat_flag <= 1'b0; 
                        state <= S_DONE;
                    end else if (idx == 7'd127) begin
                        unsat_flag <= 1'b1; 
                        state <= S_DONE;
                    end else begin
                        if (state_mem[idx] == 2'b11) begin
                            // 玩家固定的牛，直接滑過
                            if (dir == 1'b0) begin 
                                row_cnt[r] <= row_cnt[r] + 1; col_cnt[c] <= col_cnt[c] + 1;
                                area_cnt[a] <= area_cnt[a] + 1; area_visited[a] <= area_visited[a] + 1;
                                idx <= idx + 7'd1;
                                if (c == 4'd9) begin r <= r + 4'd1; c <= 4'd0; end else c <= c + 4'd1;
                            end else begin         
                                row_cnt[r] <= row_cnt[r] - 1; col_cnt[c] <= col_cnt[c] - 1;
                                area_cnt[a] <= area_cnt[a] - 1; area_visited[a] <= area_visited[a] - 1;
                                idx <= idx - 7'd1;
                                if (c == 4'd0) begin r <= r - 4'd1; c <= 4'd9; end else c <= c - 4'd1;
                            end
                        end else begin
                            case (state_mem[idx])
                                2'b00: begin // 🌟 全新邏輯：優先嘗試放空 (0)
                                    if (can_empty) begin
                                        board[idx] <= 1'b0;
                                        area_visited[a] <= area_visited[a] + 1;
                                        state_mem[idx] <= 2'b10; // 標記為：已試過空
                                        dir <= 1'b0;
                                        idx <= idx + 7'd1;
                                        if (c == 4'd9) begin r <= r + 4'd1; c <= 4'd0; end else c <= c + 4'd1;
                                    end else if (can_cow) begin
                                        // 只有在不能放空 (被 Liveness 逼迫) 時，才放牛
                                        board[idx] <= 1'b1;
                                        row_cnt[r] <= row_cnt[r] + 1; row_guess[r] <= row_guess[r] + 1;
                                        col_cnt[c] <= col_cnt[c] + 1; col_guess[c] <= col_guess[c] + 1;
                                        area_cnt[a] <= area_cnt[a] + 1; area_guess[a] <= area_guess[a] + 1;
                                        area_visited[a] <= area_visited[a] + 1;
                                        state_mem[idx] <= 2'b01; // 標記為：已試過牛
                                        dir <= 1'b0;
                                        idx <= idx + 7'd1;
                                        if (c == 4'd9) begin r <= r + 4'd1; c <= 4'd0; end else c <= c + 4'd1;
                                    end else begin
                                        dir <= 1'b1; // 死胡同
                                        idx <= idx - 7'd1;
                                        if (c == 4'd0) begin r <= r - 4'd1; c <= 4'd9; end else c <= c - 4'd1;
                                    end
                                end
                                
                                2'b10: begin // 🌟 從下游回溯回來 (已試過空，現在試牛)
                                    if (can_cow) begin
                                        board[idx] <= 1'b1;
                                        row_cnt[r] <= row_cnt[r] + 1; row_guess[r] <= row_guess[r] + 1;
                                        col_cnt[c] <= col_cnt[c] + 1; col_guess[c] <= col_guess[c] + 1;
                                        area_cnt[a] <= area_cnt[a] + 1; area_guess[a] <= area_guess[a] + 1;
                                        // 注意：放空時 area_visited 已經 +1 了，所以這裡不用再加
                                        state_mem[idx] <= 2'b01; // 轉為試過牛
                                        dir <= 1'b0;
                                        idx <= idx + 7'd1;
                                        if (c == 4'd9) begin r <= r + 4'd1; c <= 4'd0; end else c <= c + 4'd1;
                                    end else begin
                                        // 牛也不能放，徹底放棄
                                        area_visited[a] <= area_visited[a] - 1; // 復原當初放空的 visited
                                        state_mem[idx] <= 2'b00; 
                                        dir <= 1'b1; 
                                        idx <= idx - 7'd1;
                                        if (c == 4'd0) begin r <= r - 4'd1; c <= 4'd9; end else c <= c - 4'd1;
                                    end
                                end
                                
                                2'b01: begin // 🌟 從下游回溯回來 (牛也試過了，徹底死路)
                                    board[idx] <= 1'b0;
                                    row_cnt[r] <= row_cnt[r] - 1; row_guess[r] <= row_guess[r] - 1;
                                    col_cnt[c] <= col_cnt[c] - 1; col_guess[c] <= col_guess[c] - 1;
                                    area_cnt[a] <= area_cnt[a] - 1; area_guess[a] <= area_guess[a] - 1;
                                    area_visited[a] <= area_visited[a] - 1;
                                    state_mem[idx] <= 2'b00; 
                                    dir <= 1'b1; 
                                    idx <= idx - 7'd1;
                                    if (c == 4'd0) begin r <= r - 4'd1; c <= 4'd9; end else c <= c - 4'd1;
                                end
                                
                                default: state <= S_DFS;
                            endcase
                        end
                    end
                end
                
                S_DONE: begin
                    done <= 1'b1;
                    if (!start) state <= S_IDLE; 
                end
                default: state <= S_IDLE;
            endcase
        end
    end

endmodule