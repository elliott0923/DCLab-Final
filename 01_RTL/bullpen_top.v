module BullpenMusTop #(
    parameter MAX_HINT_COMPLEXITY = 4    // 在這裡設定 MUS 容許的最大尺寸
)(
    input wire clk,
    input wire rst_n,
    
    // 來自 Board info reg 的系統訊號
    input wire start_mus,                
    input wire [99:0] player_board,      
    input wire [399:0] area_map,         
    
    // 輸出給 VGA 或 DSP 處理提示
    output wire [30:0] final_mus,        
    output wire mus_done,
    output wire mus_too_large            // 新增：傳遞給外部系統的「無法解讀」訊號
);

    // 內部連接線 (Internal Wires)
    wire        solver_start;
    wire [30:0] solver_mask;
    wire        solver_done;
    wire        solver_is_unsat;
    wire        solver_timed_out;
    wire [99:0] solver_solution_unused;
    wire        extractor_too_large;
    wire        extractor_timeout;

    // 例化 MUS 提取器主管，並傳遞參數
    MusExtractor #(
        .MAX_SIZE_MUS(MAX_HINT_COMPLEXITY)
    ) extractor_inst (
        .clk(clk),
        .rst_n(rst_n),
        .start_mus(start_mus),
        .player_board(player_board),
        .area_map(area_map),
        .solver_start(solver_start),
        .solver_mask(solver_mask),
        .solver_done(solver_done),
        .solver_is_unsat(solver_is_unsat),
        .solver_timed_out(solver_timed_out),
        .final_mus(final_mus),
        .mus_done(mus_done),
        .mus_too_large(extractor_too_large),
        .mus_timeout(extractor_timeout)
    );

    // 例化可被遮罩的 DFS 運算引擎 (沿用上一版的 MaskedBullpenSolver)
    MaskedBullpenSolver solver_inst (
        .clk(clk),
        .rst_n(rst_n),
        .start(solver_start),
        .rule_mask(solver_mask),
        .area_map_in(area_map),
        .player_cows(player_board),
        .unsat_flag(solver_is_unsat),
        .timeout_flag(solver_timed_out),
        .solution_board(solver_solution_unused),
        .done(solver_done)
    );

    assign mus_too_large = extractor_too_large | extractor_timeout;

endmodule
