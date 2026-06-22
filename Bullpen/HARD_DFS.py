from z3 import *
import time

def solve_bullpen_15x15():
    N = 15  # 將維度拉高到 15
    print(f"啟動 Z3 求解器，正在解析 {N}x{N} 盤面規則...\n")
    start_time = time.time()
    
    # 1. 建立 15x15 的變數矩陣
    X = [[Int(f"X_{i}_{j}") for j in range(N)] for i in range(N)]
    s = Solver()
    
    # [物理限制]：0 或是 1
    for i in range(N):
        for j in range(N):
            s.add(And(X[i][j] >= 0, X[i][j] <= 1))

    # 2. 加入規則 A：每行、每列恰有 2 隻牛
    for i in range(N):
        s.add(Sum(X[i]) == 2)                                  # 行 (Row)
        s.add(Sum([X[k][i] for k in range(N)]) == 2)           # 列 (Column)
        
    # 3. 加入規則 B：九宮格不相鄰
    for i in range(N):
        for j in range(N):
            if j < N-1: s.add(X[i][j] + X[i][j+1] <= 1)          # 水平相鄰
            if i < N-1: s.add(X[i][j] + X[i+1][j] <= 1)          # 垂直相鄰
            if i < N-1 and j < N-1: s.add(X[i][j] + X[i+1][j+1] <= 1)  # 右下斜
            if i < N-1 and j > 0: s.add(X[i][j] + X[i+1][j-1] <= 1)    # 左下斜

    # 4. 建立測試用的 Area Map (15個區域)
    # 這裡為了保證有解且能立刻測試，我們把 "每一行" 當成一個區域 (編號 0~14)
    # 你可以把這個二維陣列替換成任何實際遊戲的截圖數據
    area_map = [[i for j in range(N)] for i in range(N)]
    
    # 計算並加入區域限制
    for area_id in range(N):
        cells = [X[i][j] for i in range(N) for j in range(N) if area_map[i][j] == area_id]
        if cells:
            s.add(Sum(cells) == 2)

    # 5. 開始求解
    print("方程式建構完畢，開始交由底層 SAT 引擎計算...")
    solve_start = time.time()
    
    if s.check() == sat:
        m = s.model()
        end_time = time.time()
        
        print(f"✅ 找到解答！")
        print(f" - Z3 運算耗時: {end_time - solve_start:.4f} 秒")
        print(f" - 總執行耗時: {end_time - start_time:.4f} 秒\n")
        
        print("=== 15x15 牛隻放置圖 ===")
        for i in range(N):
            row_str = ""
            for j in range(N):
                val = m.evaluate(X[i][j]).as_long()
                if val == 1:
                    row_str += " 🐂 "
                else:
                    row_str += f"  .  " # 用小數點代替背景比較乾淨
            print(row_str)
            
    else:
        print("❌ 這個盤面無解。")

if __name__ == "__main__":
    solve_bullpen_15x15()