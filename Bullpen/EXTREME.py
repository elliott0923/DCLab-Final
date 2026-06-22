from z3 import *
import time

def solve_bullpen_14x14_hard():
    N = 14
    K = 3  # The Hard Mode constraint: 3 bulls per row/col/region
    
    print(f"Starting Z3 Solver for {N}x{N} Hard Mode ({K} bulls per region)...\n")
    start_time = time.time()
    
    # 1. Create the 14x14 grid of variables (0 = empty, 1 = bull)
    X = [[Int(f"X_{i}_{j}") for j in range(N)] for i in range(N)]
    s = Solver()
    
    # [Physical Constraint]: Cells must be exactly 0 or 1
    for i in range(N):
        for j in range(N):
            s.add(And(X[i][j] >= 0, X[i][j] <= 1))

    # 2. Rule A: Exactly K (3) bulls per Row and Column
    for i in range(N):
        s.add(Sum(X[i]) == K)                                  # Row sum
        s.add(Sum([X[k][i] for k in range(N)]) == K)           # Col sum
        
    # 3. Rule B: No touching (Orthogonal & Diagonal)
    # The adjacency rule remains exactly the same! 
    for i in range(N):
        for j in range(N):
            if j < N-1: s.add(X[i][j] + X[i][j+1] <= 1)          # Right
            if i < N-1: s.add(X[i][j] + X[i+1][j] <= 1)          # Down
            if i < N-1 and j < N-1: s.add(X[i][j] + X[i+1][j+1] <= 1)  # Bottom-Right
            if i < N-1 and j > 0: s.add(X[i][j] + X[i+1][j-1] <= 1)    # Bottom-Left

    # 4. Define the 14x14 Area Map (Regions)
    # NOTE: I am generating a dummy map where each row is its own region (0 to 13) 
    # just so the code guarantees a solution immediately. 
    # --> REPLACE THIS WITH YOUR ACTUAL IN-GAME AREA MAP! <--
    area_map = [[i for j in range(N)] for i in range(N)]
    
    # Rule C: Exactly K (3) bulls per Region
    unique_areas = set(area for row in area_map for area in row)
    for area_id in unique_areas:
        cells = [X[i][j] for i in range(N) for j in range(N) if area_map[i][j] == area_id]
        if cells:
            s.add(Sum(cells) == K)

    # 5. Execute Solver
    print("Constraints built. Handing over to the SAT engine...")
    solve_start = time.time()
    
    if s.check() == sat:
        m = s.model()
        end_time = time.time()
        
        print(f"✅ Solution Found!")
        print(f" - Z3 Engine Time: {end_time - solve_start:.4f} seconds\n")
        
        print(f"=== {N}x{N} Bullpen Placement ===")
        for i in range(N):
            row_str = ""
            for j in range(N):
                val = m.evaluate(X[i][j]).as_long()
                if val == 1:
                    row_str += " 🐂 "
                else:
                    # Print the area ID padded with a leading zero for alignment (e.g., "04")
                    row_str += f" {str(area_map[i][j]).zfill(2)} " 
            print(row_str)
            
    else:
        print("❌ UNSAT: No solution exists for this specific area map.")

if __name__ == "__main__":
    solve_bullpen_14x14_hard()