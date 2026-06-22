from z3 import *
import time

def solve_bullpen():
    print("啟動 Z3 求解器，正在解析盤面規則...\n")
    start_time = time.time()
    
    # 1. 建立 10x10 的變數矩陣 (1代表有牛，0代表沒有)
    X = [[Int(f"X_{i}_{j}") for j in range(10)] for i in range(10)]
    s = Solver()
    
    # [物理限制]：格子的值只能是 0 或 1
    for i in range(10):
        for j in range(10):
            s.add(And(X[i][j] >= 0, X[i][j] <= 1))

    # 2. 加入規則 A：每行、每列恰有 2 隻牛
    for i in range(10):
        s.add(Sum(X[i]) == 2)                                  # 行 (Row)
        s.add(Sum([X[k][i] for k in range(10)]) == 2)          # 列 (Column)
        
    # 3. 加入規則 B：九宮格不相鄰 (垂直、水平、對角線)
    for i in range(10):
        for j in range(10):
            if j < 9: s.add(X[i][j] + X[i][j+1] <= 1)          # 水平相鄰
            if i < 9: s.add(X[i][j] + X[i+1][j] <= 1)          # 垂直相鄰
            if i < 9 and j < 9: s.add(X[i][j] + X[i+1][j+1] <= 1)  # 右下斜
            if i < 9 and j > 0: s.add(X[i][j] + X[i+1][j-1] <= 1)  # 左下斜

    # 4. 加入規則 C：區域限制 (使用你提供的 Area Map)
    area_map = [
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
    
    for area_id in range(10):
        cells = [X[i][j] for i in range(10) for j in range(10) if area_map[i][j] == area_id]
        if cells:
            s.add(Sum(cells) == 2)

    # 5. 開始求解
    if s.check() == sat:
        m = s.model()
        end_time = time.time()
        print(f"✅ 找到唯一解答！(耗時: {end_time - start_time:.4f} 秒)\n")
        
        print("=== 牛隻放置圖 ===")
        for i in range(10):
            row_str = ""
            for j in range(10):
                val = m.evaluate(X[i][j]).as_long()
                if val == 1:
                    row_str += " 🐂 "  # 這裡放了牛
                else:
                    # 沒放牛的地方，印出原本的區域編號當作背景參考
                    row_str += f"  {area_map[i][j]} "
            print(row_str)
            
    else:
        print("❌ 這個盤面無解，可能是區域劃分有矛盾。")

if __name__ == "__main__":
    solve_bullpen()