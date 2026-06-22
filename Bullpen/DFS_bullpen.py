import time

def solve_bullpen_dfs():
    # 1. 測資定義 (攤平為 1D 陣列，對應硬體的 ROM)
    area_map_2d = [
        [0, 0, 8, 8, 8, 9, 9, 9, 9, 9],
        [0, 0, 0, 8, 8, 8, 9, 9, 9, 9],
        [0, 0, 0, 8, 8, 8, 8, 9, 6, 6],
        [0, 1, 2, 3, 8, 8, 6, 6, 6, 6],
        [1, 1, 2, 3, 3, 3, 3, 3, 6, 7],
        [1, 2, 2, 2, 2, 2, 6, 6, 6, 7],
        [1, 4, 4, 2, 5, 5, 5, 6, 6, 7],
        [4, 4, 4, 4, 5, 5, 5, 6, 6, 6],
        [4, 4, 4, 4, 5, 5, 5, 6, 6, 6],
        [4, 4, 4, 4, 5, 5, 5, 5, 6, 6]
    ]
    # 將 2D 轉為 1D 陣列 (長度 100)
    area_map = [cell for row in area_map_2d for cell in row]

    # 預先計算每個區域的總格數 (用來做「容量不足」的提早剪枝)
    area_total_cells = [0] * 10
    for a in area_map:
        area_total_cells[a] += 1

    # 2. 硬體暫存器定義 (這些未來都是 Verilog 裡的 reg)
    board = [0] * 100           # 記錄每格放什麼: 1=牛, 0=空
    row_cnt = [0] * 10          # 10 個 2-bit counter (0~2)
    col_cnt = [0] * 10          # 10 個 2-bit counter (0~2)
    area_cnt = [0] * 10         # 10 個 2-bit counter (0~2)
    area_visited = [0] * 10     # 記錄每個區域已經走過幾格了
    
    global iter_count
    iter_count = 0

    # 3. 核心 DFS 演算法 (對應 Verilog 裡的 FSM)
    def dfs(idx):
        global iter_count
        iter_count += 1
        
        # 終止條件：順利走到第 100 格 (idx 0~99 都合法)
        if idx == 100:
            return True

        # 計算目前的座標與區域 (對應硬體中的 Combinational Logic)
        r = idx // 10
        c = idx % 10
        a = area_map[idx]

        # ==========================================
        # 選擇一：嘗試在這裡放「牛」(1)
        # ==========================================
        can_place_cow = True
        # 1. 檢查容量是否已滿
        if row_cnt[r] == 2 or col_cnt[c] == 2 or area_cnt[a] == 2:
            can_place_cow = False
            
        # 2. 檢查九宮格衝突 (因為我們是由左上往右下填，所以只要檢查「已經填過的左上方」即可)
        if can_place_cow:
            if r > 0 and board[idx - 10] == 1: can_place_cow = False             # 正上方
            if c > 0 and board[idx - 1] == 1: can_place_cow = False              # 左方
            if r > 0 and c > 0 and board[idx - 11] == 1: can_place_cow = False   # 左上方
            if r > 0 and c < 9 and board[idx - 9] == 1: can_place_cow = False    # 右上方

        if can_place_cow:
            # 更新暫存器狀態 (Forward)
            board[idx] = 1
            row_cnt[r] += 1
            col_cnt[c] += 1
            area_cnt[a] += 1
            area_visited[a] += 1
            
            # 進入下一格
            if dfs(idx + 1): return True
            
            # 走到死路，退回狀態 (Backtrack)
            board[idx] = 0
            row_cnt[r] -= 1
            col_cnt[c] -= 1
            area_cnt[a] -= 1
            area_visited[a] -= 1

        # ==========================================
        # 選擇二：嘗試在這裡放「空」(0)
        # ==========================================
        # 致命剪枝 (Liveness Check)：
        # 如果我們這格放空，剩下的格子還夠不夠我們湊滿 2 隻牛？
        rem_row_cells = 9 - c
        rem_col_cells = 9 - r
        rem_area_cells = area_total_cells[a] - area_visited[a] - 1
        
        can_place_empty = True
        if row_cnt[r] + rem_row_cells < 2: can_place_empty = False
        if col_cnt[c] + rem_col_cells < 2: can_place_empty = False
        if area_cnt[a] + rem_area_cells < 2: can_place_empty = False

        if can_place_empty:
            # 更新狀態 (放空不需要增加牛的計數，只要增加 visited)
            board[idx] = 0
            area_visited[a] += 1
            
            # 進入下一格
            if dfs(idx + 1): return True
            
            # 退回狀態
            area_visited[a] -= 1

        # 兩個選擇都不行，代表前面的路走錯了，退回上一層 (Return False)
        return False

    # 4. 啟動計算
    print("啟動 DFS 求解器 (Hardware-Friendly 版)...\n")
    start_time = time.time()
    
    success = dfs(0) # 從第 0 格開始
    
    end_time = time.time()
    
    if success:
        print(f"✅ 找到唯一解答！(耗時: {end_time - start_time:.4f} 秒, 探索狀態數: {iter_count} 次)\n")
        print("=== 牛隻放置圖 ===")
        for i in range(10):
            row_str = ""
            for j in range(10):
                if board[i * 10 + j] == 1:
                    row_str += " 🐂 "
                else:
                    row_str += f"  {area_map_2d[i][j]} "
            print(row_str)
    else:
        print("❌ 這個盤面無解。")

if __name__ == "__main__":
    solve_bullpen_dfs()