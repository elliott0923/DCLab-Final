import numpy as np

def solve_bullpen_hopfield():
    print("啟動 Hopfield 神經網路動力系統...\n")
    
    # 1. 定義 10x10 Area Map (使用之前的測試圖)
    area_map = np.array([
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
    ])

    N = 10
    
    # 2. 網路超參數 (Hyperparameters) - 這是 Hopfield 網路的靈魂也是地雷
    A = 1.0   # 行懲罰權重
    B = 1.0   # 列懲罰權重
    C = 1.5   # 區域懲罰權重 (通常形狀不規則，給予高一點的權重)
    D = 2.0   # 相鄰互斥權重 (絕不能相鄰)
    
    dt = 0.01          # 時間步長 (Learning rate)
    tau = 1.0          # 神經元時間常數
    iterations = 2000  # 迭代次數
    
    # Sigmoid 激勵函數的陡峭度
    def sigmoid(x, k=5.0):
        return 1.0 / (1.0 + np.exp(-k * x))

    # 3. 初始化神經元內部狀態 U (加入微小隨機雜訊打破對稱性)
    # V 是輸出的狀態 (0~1 之間)
    U = np.random.uniform(-0.1, 0.1, (N, N))
    
    # 4. 開始動態系統演化 (Euler Integration)
    for step in range(iterations):
        V = sigmoid(U)
        dU = np.zeros((N, N))
        
        for i in range(N):
            for j in range(N):
                # 算梯度: dE / dV
                
                # a. 行列懲罰梯度
                grad_row = A * (np.sum(V[i, :]) - 2.0)
                grad_col = B * (np.sum(V[:, j]) - 2.0)
                
                # b. 區域懲罰梯度
                a_id = area_map[i, j]
                grad_area = C * (np.sum(V[area_map == a_id]) - 2.0)
                
                # c. 九宮格相鄰懲罰梯度
                grad_adj = 0.0
                for di in [-1, 0, 1]:
                    for dj in [-1, 0, 1]:
                        if di == 0 and dj == 0: continue
                        ni, nj = i + di, j + dj
                        if 0 <= ni < N and 0 <= nj < N:
                            grad_adj += V[ni, nj]
                grad_adj *= D
                
                # Hopfield 動力方程式: dU/dt = -U/tau - dE/dV
                dU[i, j] = -(U[i, j] / tau) - (grad_row + grad_col + grad_area + grad_adj)
                
        # 更新內部狀態
        U += dt * dU
        
        # 每 500 步印出一次目前的總能量 (觀察是否收斂)
        if step % 500 == 0:
            print(f"Step {step:4d} | 最大神經元激發值: {np.max(V):.3f}")

    # 5. 二值化輸出結果 (大於 0.5 視為有牛)
    final_V = sigmoid(U)
    print("\n=== Hopfield 網路最終收斂狀態 ===")
    cow_count = 0
    for i in range(N):
        row_str = ""
        for j in range(N):
            if final_V[i, j] > 0.5:
                row_str += " 🐂 "
                cow_count += 1
            else:
                row_str += f"  {area_map[i,j]} "
        print(row_str)
        
    print(f"\n總共放置了 {cow_count} 隻牛 (目標: 20 隻)")

if __name__ == "__main__":
    solve_bullpen_hopfield()