import time

def solve_bullpen_15x15_dfs():
    N = 15
    TOTAL_CELLS = N * N  # 225
    
    # 1. 建立測試用的 15x15 Area Map (15個區域，編號 0~14)
    # 這裡採用 15 個 3x5 的區塊作為測試盤面
    # area_map_2d = [[(r // 3) * 3 + (c // 5) for c in range(N)] for r in range(N)]
    
    # 惡意壓力測試地圖 (DFS Killer)
    # 特色：區域被極度拉長、不規則，甚至跨越頭尾，故意癱瘓 DFS 的提早剪枝功能。
    area_map_2d = [
        [ 0,  0,  0,  0,  0,  1,  1,  1,  1,  1,  2,  2,  2,  2,  2],
        [ 3,  3,  0,  0,  4,  4,  1,  1,  5,  5,  5,  2,  2,  6,  6],
        [ 3,  3,  3,  4,  4,  4,  4,  5,  5,  5,  5,  6,  6,  6,  6],
        [ 3,  3,  7,  7,  4,  4,  8,  8,  5,  5,  9,  9,  6,  6, 10],
        [ 7,  7,  7,  7,  7,  8,  8,  8,  8,  9,  9,  9,  9, 10, 10],
        [ 7,  7, 11, 11,  8,  8, 12, 12,  9,  9, 13, 13, 10, 10, 10],
        [11, 11, 11, 11, 11, 12, 12, 12, 12, 13, 13, 13, 13, 10, 10],
        [11, 11, 14, 14, 12, 12,  0,  0, 13, 13,  1,  1, 10, 10, 14],
        [14, 14, 14, 14, 14,  0,  0,  0,  0,  1,  1,  1,  1, 14, 14],
        [14, 14,  2,  2,  0,  0,  3,  3,  1,  1,  4,  4, 14, 14, 14],
        [ 2,  2,  2,  2,  2,  3,  3,  3,  3,  4,  4,  4,  4,  4,  5],
        [ 2,  2,  6,  6,  3,  3,  7,  7,  4,  4,  8,  8,  5,  5,  5],
        [ 6,  6,  6,  6,  6,  7,  7,  7,  7,  8,  8,  8,  8,  5,  5],
        [ 6,  6,  9,  9,  7,  7, 10, 10,  8,  8, 11, 11,  5,  5, 12],
        [ 9,  9,  9,  9,  9, 10, 10, 10, 10, 11, 11, 11, 11, 12, 12]
    ]

    area_map = [area_map_2d[r][c] for r in range(N) for c in range(N)]

    # 2. 預計算：每個格子所在區域的「剩餘可用格數」(Area Remaining Liveness)
    # 這是對抗 15x15 組合爆炸最關鍵的硬體加速查表！
    area_rem = [0] * TOTAL_CELLS
    for a in range(N):
        # 找出屬於區域 a 的所有格子 index
        cells_in_area = [i for i, val in enumerate(area_map) if val == a]
        for i, idx in enumerate(cells_in_area):
            # 記錄在掃描到第 idx 格時，該區域「後面」還剩下幾格
            area_rem[idx] = len(cells_in_area) - i - 1

    # 3. 硬體暫存器定義 (未來對應 Verilog reg)
    board = [0] * TOTAL_CELLS
    row_cnt = [0] * N
    col_cnt = [0] * N
    area_cnt = [0] * N
    
    global iter_count
    iter_count = 0

    # 4. 核心 DFS 演算法
    def dfs(idx):
        global iter_count
        iter_count += 1
        
        # 終止條件：填滿 225 格
        if idx == TOTAL_CELLS:
            return True

        r = idx // N
        c = idx % N
        a = area_map[idx]

        # ==========================================
        # 分支一：嘗試放「牛」(1)
        # ==========================================
        can_place_cow = True
        # 1. 檢查容量
        if row_cnt[r] == 2 or col_cnt[c] == 2 or area_cnt[a] == 2:
            can_place_cow = False
            
        # 2. 檢查九宮格衝突 (只查左上方已填過的格子)
        if can_place_cow:
            if r > 0 and board[idx - N] == 1: can_place_cow = False               # 正上方
            if c > 0 and board[idx - 1] == 1: can_place_cow = False               # 左方
            if r > 0 and c > 0 and board[idx - N - 1] == 1: can_place_cow = False # 左上方
            if r > 0 and c < N - 1 and board[idx - N + 1] == 1: can_place_cow = False # 右上方

        if can_place_cow:
            board[idx] = 1
            row_cnt[r] += 1
            col_cnt[c] += 1
            area_cnt[a] += 1
            
            if dfs(idx + 1): return True
            
            # Backtrack
            board[idx] = 0
            row_cnt[r] -= 1
            col_cnt[c] -= 1
            area_cnt[a] -= 1

        # ==========================================
        # 分支二：嘗試放「空」(0)
        # ==========================================
        # 致命剪枝：如果放了 0，剩下的格子還湊得齊 2 隻牛嗎？
        rem_r = (N - 1) - c
        rem_c = (N - 1) - r
        rem_a = area_rem[idx]
        
        can_place_empty = True
        if row_cnt[r] + rem_r < 2: can_place_empty = False
        if col_cnt[c] + rem_c < 2: can_place_empty = False
        if area_cnt[a] + rem_a < 2: can_place_empty = False

        if can_place_empty:
            # 放空不用加計數器，直接進入下一層
            if dfs(idx + 1): return True

        # 兩條路都死胡同，退回上一格
        return False

    # 5. 啟動計算
    print(f"啟動 DFS 求解器 (Hardware-Friendly 版) - 盤面大小: {N}x{N}...\n")
    start_time = time.time()
    
    success = dfs(0)
    
    end_time = time.time()
    
    if success:
        print(f"✅ 找到解答！(耗時: {end_time - start_time:.4f} 秒, 探索狀態數: {iter_count:,} 次)\n")
        print(f"=== {N}x{N} 牛隻放置圖 ===")
        for i in range(N):
            row_str = ""
            for j in range(N):
                if board[i * N + j] == 1:
                    row_str += " 🐂 "
                else:
                    # 補齊格式，讓 10 以上的兩位數對齊
                    area_id_str = str(area_map_2d[i][j]).zfill(2)
                    row_str += f" {area_id_str} "
            print(row_str)
    else:
        print("❌ 這個盤面無解。")

if __name__ == "__main__":
    solve_bullpen_15x15_dfs()