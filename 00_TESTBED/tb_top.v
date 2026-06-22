`timescale 1ns/1ps

module tb_BullpenMusTop();

    reg clk;
    reg rst_n;
    reg start_mus;
    reg [99:0] player_board;
    reg [399:0] area_map;
    
    wire [30:0] final_mus;
    wire mus_done;
    wire mus_too_large; // 接收過大放棄訊號

    // 例化 Top 模組
    BullpenMusTop uut (
        .clk(clk),
        .rst_n(rst_n),
        .start_mus(start_mus),
        .player_board(player_board),
        .area_map(area_map),
        .final_mus(final_mus),
        .mus_done(mus_done),
        .mus_too_large(mus_too_large)
    );

    always #10 clk = ~clk; // 50MHz

    integer i;
    reg [3:0] map_mem [0:99];

    // ==========================================
    // 視覺化 Task：印出盤面與玩家狀態
    // ==========================================
    task print_boards;
        integer r, c;
        begin
            $display("\n--- 🗺️ Game Board (Area Map) ---");
            for (r=0; r<10; r=r+1) begin
                for (c=0; c<10; c=c+1) begin
                    $write("%2d ", map_mem[r*10+c]);
                end
                $write("\n");
            end
            
            $display("\n--- 🐂 Player Placement ---");
            for (r=0; r<10; r=r+1) begin
                for (c=0; c<10; c=c+1) begin
                    if (player_board[r*10+c]) $write(" 🐂");
                    else $write(" . ");
                end
                $write("\n");
            end
        end
    endtask

    // ==========================================
    // 視覺化 Task：將 31-bit Mask 轉為人類語言
    // ==========================================
    task print_mus_words;
        input [30:0] mask;
        integer b;
        begin
            $display("👉 Human Readable MUS (導致死結的規則):");
            if (mask == 0) $display("   (無，盤面目前合法 SAT)");
            else begin
                for (b=0; b<10; b=b+1)   if (mask[b]) $display("   ❌ [規則] 第 %0d 行 (Row) 容量限制", b);
                for (b=10; b<20; b=b+1)  if (mask[b]) $display("   ❌ [規則] 第 %0d 列 (Col) 容量限制", b-10);
                for (b=20; b<30; b=b+1)  if (mask[b]) $display("   ❌ [規則] 區域 %0d (Area) 容量限制", b-20);
                if (mask[30])            $display("   ❌ [規則] 牛隻九宮格不相鄰限制");
            end
        end
    endtask

    // ==========================================
    // 主測試流程
    // ==========================================
    initial begin
        clk = 0; rst_n = 0; start_mus = 0;
        player_board = 100'd0;

        // 載入地圖
        map_mem[0]=0; map_mem[1]=0; map_mem[2]=8; map_mem[3]=8; map_mem[4]=8; map_mem[5]=9; map_mem[6]=9; map_mem[7]=9; map_mem[8]=9; map_mem[9]=9;
        map_mem[10]=0; map_mem[11]=0; map_mem[12]=0; map_mem[13]=8; map_mem[14]=8; map_mem[15]=8; map_mem[16]=9; map_mem[17]=9; map_mem[18]=9; map_mem[19]=9;
        map_mem[20]=0; map_mem[21]=0; map_mem[22]=0; map_mem[23]=8; map_mem[24]=8; map_mem[25]=8; map_mem[26]=8; map_mem[27]=9; map_mem[28]=6; map_mem[29]=6;
        map_mem[30]=0; map_mem[31]=1; map_mem[32]=2; map_mem[33]=3; map_mem[34]=8; map_mem[35]=8; map_mem[36]=6; map_mem[37]=6; map_mem[38]=6; map_mem[39]=6;
        map_mem[40]=1; map_mem[41]=1; map_mem[42]=2; map_mem[43]=3; map_mem[44]=3; map_mem[45]=3; map_mem[46]=3; map_mem[47]=3; map_mem[48]=6; map_mem[49]=7;
        map_mem[50]=1; map_mem[51]=2; map_mem[52]=2; map_mem[53]=2; map_mem[54]=2; map_mem[55]=2; map_mem[56]=6; map_mem[57]=6; map_mem[58]=6; map_mem[59]=7;
        map_mem[60]=1; map_mem[61]=4; map_mem[62]=4; map_mem[63]=2; map_mem[64]=5; map_mem[65]=5; map_mem[66]=5; map_mem[67]=6; map_mem[68]=6; map_mem[69]=7;
        map_mem[70]=4; map_mem[71]=4; map_mem[72]=4; map_mem[73]=4; map_mem[74]=5; map_mem[75]=5; map_mem[76]=5; map_mem[77]=6; map_mem[78]=6; map_mem[79]=6;
        map_mem[80]=4; map_mem[81]=4; map_mem[82]=4; map_mem[83]=4; map_mem[84]=5; map_mem[85]=5; map_mem[86]=5; map_mem[87]=6; map_mem[88]=6; map_mem[89]=6;
        map_mem[90]=4; map_mem[91]=4; map_mem[92]=4; map_mem[93]=4; map_mem[94]=5; map_mem[95]=5; map_mem[96]=5; map_mem[97]=5; map_mem[98]=6; map_mem[99]=6;

        for (i = 0; i < 100; i = i + 1) begin
            area_map[i*4 +: 4] = map_mem[i];
        end

        // ==========================================
        // 🧪 測試一：同行衝突 (Row 0 有 3 隻牛)
        // ==========================================
        $display("\n==================================================");
        $display("🚀 測試一啟動：同行衝突 (Row 0)");
        $display("==================================================");
        player_board = 100'd0;
        player_board[0] = 1'b1;  // (0,0)
        player_board[2] = 1'b1;  // (0,2)
        player_board[4] = 1'b1;  // (0,4)
        print_boards();

        #50 rst_n = 1; #20 start_mus = 1; #20 start_mus = 0;
        wait(mus_done);
        
        $display("\n=== 💡 萃取完成 ===");
        if (mus_too_large) $display("⚠️ MUS 過大，放棄提示。");
        else begin
            $display("Final Mask: %31b", final_mus);
            print_mus_words(final_mus);
        end
        #50 rst_n = 0; // 重置硬體準備下一個測試

        // ==========================================
        // 🧪 測試二：相鄰衝突 (斜角互碰)
        // ==========================================
        $display("\n==================================================");
        $display("🚀 測試二啟動：相鄰規則衝突");
        $display("==================================================");
        player_board = 100'd0;
        player_board[45] = 1'b1; // (4,5)
        player_board[56] = 1'b1; // (5,6) 位於 (4,5) 的右下方，觸發相鄰
        print_boards();

        #50 rst_n = 1; #20 start_mus = 1; #20 start_mus = 0;
        wait(mus_done);
        
        $display("\n=== 💡 萃取完成 ===");
        if (mus_too_large) $display("⚠️ MUS 過大，放棄提示。");
        else begin
            $display("Final Mask: %31b", final_mus);
            print_mus_words(final_mus);
        end
        #50 rst_n = 0;

        // ==========================================
        // 🧪 測試二b：Special
        // ==========================================
        $display("\n==================================================");
        $display("🚀 測試二b啟動：Special");
        $display("==================================================");
        player_board = 100'd0;
        player_board[59] = 1'b1; // Here should not place Bull
        print_boards();

        #50 rst_n = 1; #20 start_mus = 1; #20 start_mus = 0;
        wait(mus_done);
        
        $display("\n=== 💡 萃取完成 ===");
        if (mus_too_large) $display("⚠️ MUS 過大，放棄提示。");
        else begin
            $display("Final Mask: %31b", final_mus);
            print_mus_words(final_mus);
        end
        #50 rst_n = 0;


        // ==========================================
        // 🧪 測試二c：Special
        // ==========================================
        $display("\n==================================================");
        $display("🚀 測試二c啟動：Special");
        $display("==================================================");
        player_board = 100'd0;
        player_board[43] = 1'b1; // Here should not place Bull
        print_boards();

        #50 rst_n = 1; #20 start_mus = 1; #20 start_mus = 0;
        wait(mus_done);
        
        $display("\n=== 💡 萃取完成 ===");
        if (mus_too_large) $display("⚠️ MUS 過大，放棄提示。");
        else begin
            $display("Final Mask: %31b", final_mus);
            print_mus_words(final_mus);
        end
        #50 rst_n = 0;

        // ==========================================
        // 🧪 測試二d：Special
        // ==========================================
        $display("\n==================================================");
        $display("🚀 測試二d啟動：Special");
        $display("==================================================");
        player_board = 100'd0;
        player_board[51] = 1'b1; // Here should not place Bull
        print_boards();

        #50 rst_n = 1; #20 start_mus = 1; #20 start_mus = 0;
        wait(mus_done);
        
        $display("\n=== 💡 萃取完成 ===");
        if (mus_too_large) $display("⚠️ MUS 過大，放棄提示。");
        else begin
            $display("Final Mask: %31b", final_mus);
            print_mus_words(final_mus);
        end
        #50 rst_n = 0;

        // ==========================================
        // 🧪 測試三：隱蔽的區域衝突 (Area 8 塞 3 隻)
        // ==========================================
        $display("\n==================================================");
        $display("🚀 測試三啟動：隱蔽的區域衝突 (Area 8)");
        $display("==================================================");
        // 故意避開同行、同列與相鄰，但皆位於 Area 8
        player_board = 100'd0;
        player_board[2]  = 1'b1; // (0,2) Area 8
        player_board[15] = 1'b1; // (1,5) Area 8
        player_board[23] = 1'b1; // (2,3) Area 8
        print_boards();

        #50 rst_n = 1; #20 start_mus = 1; #20 start_mus = 0;
        wait(mus_done);
        
        $display("\n=== 💡 萃取完成 ===");
        if (mus_too_large) $display("⚠️ MUS 過大，放棄提示。");
        else begin
            $display("Final Mask: %31b", final_mus);
            print_mus_words(final_mus);
        end

        #100 $finish;
    end
endmodule