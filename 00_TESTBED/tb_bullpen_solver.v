`timescale 1ns/1ps

module tb_BullpenSolver();

    // ==========================================
    // 訊號宣告
    // ==========================================
    reg          clk;
    reg          rst_n;
    reg          input_valid;
    reg  [399:0] data_in;

    wire [99:0]  data_out;
    wire         output_valid;

    // ==========================================
    // 例化待測物 (Device Under Test)
    // ==========================================
    BullpenSolver dut (
        .clk(clk),
        .rst_n(rst_n),
        .input_valid(input_valid),
        .data_in(data_in),
        .data_out(data_out),
        .output_valid(output_valid)
    );

    // ==========================================
    // 時鐘生成 (50MHz)
    // ==========================================
    always #10 clk = ~clk;

    // ==========================================
    // 記憶體與變數宣告
    // ==========================================
    reg [3:0] map_mem [0:99];
    integer i, r, c;
    
    // 效能計算
    integer cycle_count;
    reg     is_solving;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            cycle_count <= 0;
            is_solving <= 0;
        end else begin
            if (input_valid) is_solving <= 1;
            else if (output_valid) is_solving <= 0;
            
            if (is_solving && !output_valid) cycle_count <= cycle_count + 1;
        end
    end

    // ==========================================
    // 主測試流程
    // ==========================================
    initial begin
        // 1. 初始化訊號
        clk = 0;
        rst_n = 0;
        input_valid = 0;
        data_in = 0;

        // 2. 載入 10x10 測試地圖 (Area Map)
        // Row 0
        map_mem[0]=0; map_mem[1]=0; map_mem[2]=8; map_mem[3]=8; map_mem[4]=8; map_mem[5]=9; map_mem[6]=9; map_mem[7]=9; map_mem[8]=9; map_mem[9]=9;
        // Row 1
        map_mem[10]=0; map_mem[11]=0; map_mem[12]=0; map_mem[13]=8; map_mem[14]=8; map_mem[15]=8; map_mem[16]=9; map_mem[17]=9; map_mem[18]=9; map_mem[19]=9;
        // Row 2
        map_mem[20]=0; map_mem[21]=0; map_mem[22]=0; map_mem[23]=8; map_mem[24]=8; map_mem[25]=8; map_mem[26]=8; map_mem[27]=9; map_mem[28]=6; map_mem[29]=6;
        // Row 3
        map_mem[30]=0; map_mem[31]=1; map_mem[32]=2; map_mem[33]=3; map_mem[34]=8; map_mem[35]=8; map_mem[36]=6; map_mem[37]=6; map_mem[38]=6; map_mem[39]=6;
        // Row 4
        map_mem[40]=1; map_mem[41]=1; map_mem[42]=2; map_mem[43]=3; map_mem[44]=3; map_mem[45]=3; map_mem[46]=3; map_mem[47]=3; map_mem[48]=6; map_mem[49]=7;
        // Row 5
        map_mem[50]=1; map_mem[51]=2; map_mem[52]=2; map_mem[53]=2; map_mem[54]=2; map_mem[55]=2; map_mem[56]=6; map_mem[57]=6; map_mem[58]=6; map_mem[59]=7;
        // Row 6
        map_mem[60]=1; map_mem[61]=4; map_mem[62]=4; map_mem[63]=2; map_mem[64]=5; map_mem[65]=5; map_mem[66]=5; map_mem[67]=6; map_mem[68]=6; map_mem[69]=7;
        // Row 7
        map_mem[70]=4; map_mem[71]=4; map_mem[72]=4; map_mem[73]=4; map_mem[74]=5; map_mem[75]=5; map_mem[76]=5; map_mem[77]=6; map_mem[78]=6; map_mem[79]=6;
        // Row 8
        map_mem[80]=4; map_mem[81]=4; map_mem[82]=4; map_mem[83]=4; map_mem[84]=5; map_mem[85]=5; map_mem[86]=5; map_mem[87]=6; map_mem[88]=6; map_mem[89]=6;
        // Row 9
        map_mem[90]=4; map_mem[91]=4; map_mem[92]=4; map_mem[93]=4; map_mem[94]=5; map_mem[95]=5; map_mem[96]=5; map_mem[97]=5; map_mem[98]=6; map_mem[99]=6;

        // 利用 indexed part-select 將陣列打包進 400-bit 暫存器
        for (i = 0; i < 100; i = i + 1) begin
            data_in[i*4 +: 4] = map_mem[i];
        end

        // 3. 執行 Reset
        #50;
        rst_n = 1;
        #20;

        // 4. 觸發 Valid 啟動硬體求解
        input_valid = 1;
        #20;
        input_valid = 0;

        // 5. 等待求解器完成 (Handshake)
        $display("\n[Testbench] 地圖載入完成，等待硬體求解中...\n");
        wait(output_valid);

        // 6. 印出結果
        $display("=== ✅ Bullpen 解答發現！ ===");
        $display("硬體運算時間: %0d Clock Cycles", cycle_count);
        $display("==================================\n");

        for (r = 0; r < 10; r = r + 1) begin
            for (c = 0; c < 10; c = c + 1) begin
                if (data_out[r*10 + c])
                    $write(" 🐂 ");
                else
                    $write(" .  ");
            end
            $write("\n");
        end
        $display("\n==================================");

        // 結束模擬
        #100;
        $finish;
    end

    // ==========================================
    // 安全機制：防止狀態機死鎖 (Timeout)
    // ==========================================
    initial begin
        // 設定五百萬個週期的強制結束點
        #100000000;
        $display("❌ [Error] 模擬逾時 (Timeout)！請檢查 FSM 是否進入死循環。");
        $finish;
    end

endmodule