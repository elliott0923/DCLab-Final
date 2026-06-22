#include <stdio.h>
#include <stdlib.h> // 提供 rand() 功能
#include "system.h"
#include "io.h"

// ==========================================
// 硬體常數與暫存器定義
// ==========================================
#define MAX_RULES 31
#define MAX_SIZE 4

// 注意：請確保 MASKED_DFS_0_BASE 與你 system.h 中的名稱一致！
// 如果編譯找不到這個字，請去 system.h 裡面搜尋你的模組名稱
#ifndef MASKED_DFS_0_BASE
#define MASKED_DFS_0_BASE 0x00000000 // 如果找不到，先寫死一個位址防呆
#endif

#define HW_MASK_REG   MASKED_DFS_0_BASE + 0
#define HW_START_REG  MASKED_DFS_0_BASE + 4
#define HW_DONE_REG   MASKED_DFS_0_BASE + 8
#define HW_RESULT_REG MASKED_DFS_0_BASE + 12

// ==========================================
// 底層硬體控制函數
// ==========================================
int is_unsat_with_mask(unsigned int mask) {
    IOWR_32DIRECT(HW_MASK_REG, 0, mask);
    IOWR_32DIRECT(HW_START_REG, 0, 1);
    
    // 輪詢等待硬體運算完成 (Polling)
    while (IORD_32DIRECT(HW_DONE_REG, 0) == 0); 
    
    return IORD_32DIRECT(HW_RESULT_REG, 0); // 1 代表 UNSAT
}

// ==========================================
// 輔助函數：隨機打亂陣列 (Fisher-Yates Shuffle)
// ==========================================
void shuffle_rules(unsigned int *array, int n) {
    if (n > 1) {
        for (int i = 0; i < n - 1; i++) {
            int j = i + rand() / (RAND_MAX / (n - i) + 1);
            unsigned int t = array[j];
            array[j] = array[i];
            array[i] = t;
        }
    }
}

// ==========================================
// 輔助函數：LUT 翻譯官 (將 ID 轉為文字)
// ==========================================
void display_human_readable_hint(unsigned int *mus_list, int count) {
    printf("\n=== 💡 邏輯死結分析報告 ===\n");
    printf("FPGA 萃取出 %d 條導致矛盾的致命規則：\n", count);
    
    for(int i = 0; i < count; i++) {
        int rule = mus_list[i];
        if (rule >= 0 && rule <= 9) {
            printf(" ❌ 第 %d 行容量已滿\n", rule);
        } else if (rule >= 10 && rule <= 19) {
            printf(" ❌ 第 %d 列容量已滿\n", rule - 10);
        } else if (rule >= 20 && rule <= 29) {
            printf(" ❌ 區域 %d 空間不足\n", rule - 20);
        } else if (rule == 30) {
            printf(" ❌ 觸發九宮格相鄰互斥\n");
        }
    }
    printf("\n👉 提示：請觀察上述條件的交集處，並嘗試收回最近放置的牛隻。\n");
    printf("=============================\n");
}

// ==========================================
// 核心演算法：Deletion Filter
// ==========================================
void find_mus_to_explain() {
    unsigned int current_mask = 0x7FFFFFFF; // 0x7FFFFFFF = 31 個 1 (開啟所有規則)
    unsigned int mus_list[MAX_SIZE];
    int mus_count = 0;

    printf("啟動 FPGA 加速 MUS 萃取引擎...\n");

    if (!is_unsat_with_mask(current_mask)) {
        printf("✅ 盤面目前合法，無邏輯衝突。\n");
        return;
    }

    unsigned int to_consider[MAX_RULES];
    for (int i = 0; i < MAX_RULES; i++) to_consider[i] = i;

    shuffle_rules(to_consider, MAX_RULES);

    for (int i = 0; i < MAX_RULES; i++) {
        int rule_id = to_consider[i];
        unsigned int test_mask = current_mask & ~(1 << rule_id);
        
        if (is_unsat_with_mask(test_mask)) {
            // 冗員：拔掉後依然死結，永久捨棄
            current_mask = test_mask;
        } else {
            // 核心：拔掉後死結解開，這條是 MUS
            mus_list[mus_count++] = rule_id;
            if (mus_count == MAX_SIZE) break;
        }
    }

    display_human_readable_hint(mus_list, mus_count);
}

// ==========================================
// 程式進入點
// ==========================================
int main() {
    printf("Nios II 系統啟動完成。\n");
    
    // 實務上，這裡會是一個無窮迴圈，等待玩家觸發按鈕中斷 (Interrupt)
    // 這裡直接模擬呼叫一次作為測試
    find_mus_to_explain();
    
    return 0;
}