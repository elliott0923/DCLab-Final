// --------------------------------------------------------------------
// Copyright (c) 2010 by Terasic Technologies Inc. 
// --------------------------------------------------------------------
//
// Permission:
//
//   Terasic grants permission to use and modify this code for use
//   in synthesis for all Terasic Development Boards and Altera Development 
//   Kits made by Terasic.  Other use of this code, including the selling 
//   ,duplication, or modification of any portion is strictly prohibited.
//
// Disclaimer:
//
//   This VHDL/Verilog or C/C++ source code is intended as a design reference
//   which illustrates how these types of functions can be implemented.
//   It is the user's responsibility to verify their design for
//   consistency and functionality through the use of formal
//   verification methods.  Terasic provides no warranty regarding the use 
//   or functionality of this code.
//
// --------------------------------------------------------------------
//           
//                     Terasic Technologies Inc
//                     356 Fu-Shin E. Rd Sec. 1. JhuBei City,
//                     HsinChu County, Taiwan
//                     302
//
//                     web: http://www.terasic.com/
//                     email: support@terasic.com
//
// --------------------------------------------------------------------
// Last Compile Tools: NIOS II 9.1 SP2(Build 350)
/* Revision 2.0
 * 
 * 
 */
#include <stdio.h>
#include <string.h>
#include <stdlib.h>
#include <io.h>
#include <fcntl.h>

#include "system.h"
#include "alt_types.h"
#include <unistd.h>  // usleep 
#include "sys/alt_irq.h"

#include "cy7c67200.h"
#include "lcp_cmd.h"
#include "lcp_data.h"
#include "LCD.h"
#include "VGA.h"
#include "SEG7.h"
#include "bullpen_generated_map.h"

/* -----------------------------------------------------------------------
 * HPI implementation
 *
 * The c67x00 chip also support control via SPI or HSS serial
 * interfaces.  However, this driver assumes that register access can
 * be performed from IRQ context.  While this is a safe assuption with
 * the HPI interface, it is not true for the serial interfaces.
 */

/* HPI registers */
#define HPI_DATA    0
#define HPI_MAILBOX 1
#define HPI_ADDR    2
#define HPI_STATUS  3
//------------------------------ function declaration ----------------------------//
//-------------USB operation -----------
/*****************************************************************************/
/**
*
* This function writes data to the internal registers of the Cypress
* CY7C67200 USB controller.
*
* @param    Address is the address of the register.
* @param    Data is the data to be written to the register.
*
* @return   None
*
* @note     None
*
******************************************************************************/
void UsbWrite(alt_u16 Address, alt_u16 Data);

/*****************************************************************************/
/**
*
* This function reads data from the internal registers of the Cypress
* CY7C67200 USB controller.
*
* @param    Address is the address of the register.
*
* @return   The data read from the specified address
*
* @note     None
*
******************************************************************************/
alt_u16 UsbRead(alt_u16 Address);

/*****************************************************************************/
/**
*
* This function does a software reset of the Cypress CY7C67200 USB controller.
*
* @param    UsbBaseAddress is the starting location of the USB internal memory
*           to which this bin file data is written.
*
* @return   None
*
* @note     None
*
******************************************************************************/
void UsbSoftReset();
//--------------------------------------
int maxmin(int no, int max, int min)
{
 if(no>max) {no=max;}
 if(no<min) {no=min;}

 return(no);
}

#define BULLPEN_HOST_VALID 0x20000
#define BULLPEN_HOST_TOGGLE 0x10000
#define BULLPEN_HOST_SOLVE 0x08000
#define BULLPEN_HOST_ROUTE 0x04000
#define BULLPEN_HOST_ROUTE_READY 0x02000
#define BULLPEN_HOST_PLAYER 0x00010
#define BULLPEN_HOST_AREA_MASK 0x0000f
#define BULLPEN_MOUSE_LEFT 0x0400
#define BULLPEN_MOUSE_RIGHT 0x0800
#define BULLPEN_NEXT_X0 16
#define BULLPEN_NEXT_X1 104
#define BULLPEN_NEXT_Y0 40
#define BULLPEN_NEXT_Y1 84

static alt_u16 bullpen_host_toggle = 0;

static const char BULLPEN_TEST_PLAYERS[101] = BULLPEN_GENERATED_PLAYERS;
static const char BULLPEN_TEST_AREA[101] = BULLPEN_GENERATED_AREA;

#define BULLPEN_ROUTE_MAX_POINTS 20
#define BULLPEN_ROW_COMBO_MAX 45
#define BULLPEN_DP_INF 255
#define BULLPEN_ENABLE_BLOCKING_ROUTE_OPTIMIZER 0

static alt_u8 bullpen_area_cells[100];
static alt_u8 bullpen_solution_cells[BULLPEN_ROUTE_MAX_POINTS];
static alt_u8 bullpen_route_cells[BULLPEN_ROUTE_MAX_POINTS];
static alt_u8 bullpen_solution_board_host[100];
static alt_u8 bullpen_row_a[10 * BULLPEN_ROW_COMBO_MAX];
static alt_u8 bullpen_row_b[10 * BULLPEN_ROW_COMBO_MAX];
static alt_u8 bullpen_row_combo_count[10];
static alt_u8 *bullpen_dp_table = NULL;
static alt_u32 bullpen_dp_table_bytes = 0;

static int HexToNibble(char ch)
{
    if (ch >= '0' && ch <= '9') {
        return ch - '0';
    }
    if (ch >= 'a' && ch <= 'f') {
        return ch - 'a' + 10;
    }
    if (ch >= 'A' && ch <= 'F') {
        return ch - 'A' + 10;
    }
    return -1;
}

static int BullpenMouseInNextButton(alt_u16 x, alt_u16 y)
{
    return x >= BULLPEN_NEXT_X0 && x < BULLPEN_NEXT_X1 &&
           y >= BULLPEN_NEXT_Y0 && y < BULLPEN_NEXT_Y1;
}

static void BullpenHostWriteCell(int idx, int player, int area)
{
    alt_u32 ledr_value;

    bullpen_host_toggle ^= 1;
    ledr_value = BULLPEN_HOST_VALID |
                 (bullpen_host_toggle ? BULLPEN_HOST_TOGGLE : 0) |
                 (player ? BULLPEN_HOST_PLAYER : 0) |
                 (area & BULLPEN_HOST_AREA_MASK);

    IOWR(LEDG_BASE, 0, idx & 0x7f);
    IOWR(LEDR_BASE, 0, ledr_value);
    usleep(5000);
    IOWR(LEDR_BASE, 0, 0);
    IOWR(LEDG_BASE, 0, idx & 0x7f);
    usleep(1000);
}

static void BullpenHostWriteRoutePacket(int route_idx, int cell_idx, int ready)
{
    alt_u32 ledr_value;

    bullpen_host_toggle ^= 1;
    ledr_value = BULLPEN_HOST_VALID |
                 BULLPEN_HOST_ROUTE |
                 (bullpen_host_toggle ? BULLPEN_HOST_TOGGLE : 0) |
                 (ready ? BULLPEN_HOST_ROUTE_READY : 0) |
                 (cell_idx & 0x7f);

    IOWR(LEDG_BASE, 0, route_idx & 0x1f);
    IOWR(LEDR_BASE, 0, ledr_value);
    usleep(5000);
    IOWR(LEDR_BASE, 0, 0);
    IOWR(LEDG_BASE, 0, route_idx & 0x1f);
    usleep(1000);
}

static int BullpenAbsInt(int a, int b)
{
    return (a >= b) ? (a - b) : (b - a);
}

static int BullpenCellX(int cell_idx)
{
    return (cell_idx % 10) + 1;
}

static int BullpenCellY(int cell_idx)
{
    return 10 - (cell_idx / 10);
}

static alt_u8 BullpenRouteDist(int a, int b)
{
    int dx = BullpenAbsInt(BullpenCellX(a), BullpenCellX(b));
    int dy = BullpenAbsInt(BullpenCellY(a), BullpenCellY(b));
    return (alt_u8)((dx >= dy) ? dx : dy);
}

static void BullpenBuildRowCombos(void)
{
    int row;
    int c0;
    int c1;
    int base;

    for (row = 0; row < 10; row++) {
        base = row * BULLPEN_ROW_COMBO_MAX;
        bullpen_row_combo_count[row] = 0;
        for (c0 = 0; c0 < 10; c0++) {
            for (c1 = c0 + 2; c1 < 10; c1++) {
                if (bullpen_row_combo_count[row] < BULLPEN_ROW_COMBO_MAX) {
                    bullpen_row_a[base + bullpen_row_combo_count[row]] = (alt_u8)c0;
                    bullpen_row_b[base + bullpen_row_combo_count[row]] = (alt_u8)c1;
                    bullpen_row_combo_count[row]++;
                }
            }
        }
    }
}

static int BullpenSolveRows(int row, alt_u16 prev_mask,
                            alt_u8 col_count[10],
                            alt_u8 area_count[10])
{
    int combo;
    int c0;
    int c1;
    int cell0;
    int cell1;
    int area0;
    int area1;
    int remaining_rows;
    int i;
    alt_u16 row_mask;

    if (row == 10) {
        for (i = 0; i < 10; i++) {
            if (col_count[i] != 2 || area_count[i] != 2) {
                return 0;
            }
        }
        return 1;
    }

    remaining_rows = 9 - row;
    for (combo = 0; combo < bullpen_row_combo_count[row]; combo++) {
        c0 = bullpen_row_a[row * BULLPEN_ROW_COMBO_MAX + combo];
        c1 = bullpen_row_b[row * BULLPEN_ROW_COMBO_MAX + combo];
        row_mask = (alt_u16)((1u << c0) | (1u << c1));

        if ((prev_mask & row_mask) != 0) {
            continue;
        }
        if ((prev_mask & ((row_mask << 1) & 0x03ff)) != 0) {
            continue;
        }
        if ((prev_mask & (row_mask >> 1)) != 0) {
            continue;
        }
        if (col_count[c0] >= 2 || col_count[c1] >= 2) {
            continue;
        }

        cell0 = row * 10 + c0;
        cell1 = row * 10 + c1;
        area0 = bullpen_area_cells[cell0];
        area1 = bullpen_area_cells[cell1];
        if (area0 > 9 || area1 > 9) {
            continue;
        }
        if (area_count[area0] >= 2 || area_count[area1] >= 2) {
            continue;
        }
        if (area0 == area1 && area_count[area0] >= 1) {
            continue;
        }

        col_count[c0]++;
        col_count[c1]++;
        area_count[area0]++;
        area_count[area1]++;
        bullpen_solution_board_host[cell0] = 1;
        bullpen_solution_board_host[cell1] = 1;

        for (i = 0; i < 10; i++) {
            if (col_count[i] + remaining_rows < 2 ||
                area_count[i] + (remaining_rows * 2) < 2) {
                break;
            }
        }

        if (i == 10 && BullpenSolveRows(row + 1, row_mask, col_count, area_count)) {
            return 1;
        }

        bullpen_solution_board_host[cell0] = 0;
        bullpen_solution_board_host[cell1] = 0;
        area_count[area1]--;
        area_count[area0]--;
        col_count[c1]--;
        col_count[c0]--;
    }

    return 0;
}

static int BullpenSolveHostBoard(void)
{
    alt_u8 col_count[10];
    alt_u8 area_count[10];
    int i;
    int point_count;

    memset(col_count, 0, sizeof(col_count));
    memset(area_count, 0, sizeof(area_count));
    memset(bullpen_solution_board_host, 0, sizeof(bullpen_solution_board_host));
    BullpenBuildRowCombos();

    if (!BullpenSolveRows(0, 0, col_count, area_count)) {
        return 0;
    }

    point_count = 0;
    for (i = 0; i < 100 && point_count < BULLPEN_ROUTE_MAX_POINTS; i++) {
        if (bullpen_solution_board_host[i]) {
            bullpen_solution_cells[point_count++] = (alt_u8)i;
        }
    }
    return point_count == BULLPEN_ROUTE_MAX_POINTS;
}

static int BullpenComputeOptimalRoute(void)
{
    const int n = BULLPEN_ROUTE_MAX_POINTS;
    const int start_cell = 90;
    alt_u32 total_masks = 1u << BULLPEN_ROUTE_MAX_POINTS;
    alt_u32 bytes = total_masks * BULLPEN_ROUTE_MAX_POINTS;
    alt_u32 mask;
    alt_u32 next_mask;
    alt_u32 full_mask;
    int last;
    int next;
    int best_last;
    int pos;
    int prev;
    alt_u8 cur;
    alt_u8 cand;
    alt_u8 best;
    alt_u8 target;
    alt_u32 idx;
    alt_u32 prev_mask;

    if (bullpen_dp_table == NULL || bullpen_dp_table_bytes < bytes) {
        if (bullpen_dp_table != NULL) {
            free(bullpen_dp_table);
        }
        bullpen_dp_table = (alt_u8 *)malloc(bytes);
        bullpen_dp_table_bytes = bullpen_dp_table ? bytes : 0;
    }
    if (bullpen_dp_table == NULL) {
        printf("\n[BULLPEN HOST] DP malloc failed (%lu bytes).\n", (unsigned long)bytes);
        return 0;
    }

    memset(bullpen_dp_table, BULLPEN_DP_INF, bytes);
    for (last = 0; last < n; last++) {
        bullpen_dp_table[((1u << last) * n) + last] =
            BullpenRouteDist(start_cell, bullpen_solution_cells[last]);
    }

    for (mask = 1; mask < total_masks; mask++) {
        for (last = 0; last < n; last++) {
            if ((mask & (1u << last)) == 0) {
                continue;
            }
            cur = bullpen_dp_table[mask * n + last];
            if (cur == BULLPEN_DP_INF) {
                continue;
            }
            for (next = 0; next < n; next++) {
                if (mask & (1u << next)) {
                    continue;
                }
                next_mask = mask | (1u << next);
                idx = next_mask * n + next;
                cand = cur + BullpenRouteDist(bullpen_solution_cells[last],
                                              bullpen_solution_cells[next]);
                if (cand < bullpen_dp_table[idx]) {
                    bullpen_dp_table[idx] = cand;
                }
            }
        }
    }

    full_mask = total_masks - 1;
    best = BULLPEN_DP_INF;
    best_last = 0;
    for (last = 0; last < n; last++) {
        cand = bullpen_dp_table[full_mask * n + last] +
               BullpenRouteDist(bullpen_solution_cells[last], start_cell);
        if (cand < best) {
            best = cand;
            best_last = last;
        }
    }

    mask = full_mask;
    last = best_last;
    for (pos = n - 1; pos >= 0; pos--) {
        bullpen_route_cells[pos] = bullpen_solution_cells[last];
        prev_mask = mask & ~(1u << last);
        if (prev_mask == 0) {
            break;
        }
        target = bullpen_dp_table[mask * n + last];
        for (prev = 0; prev < n; prev++) {
            if ((prev_mask & (1u << prev)) == 0) {
                continue;
            }
            cand = bullpen_dp_table[prev_mask * n + prev] +
                   BullpenRouteDist(bullpen_solution_cells[prev],
                                    bullpen_solution_cells[last]);
            if (cand == target) {
                last = prev;
                mask = prev_mask;
                break;
            }
        }
    }

    printf("\n[BULLPEN HOST] Optimal route ready, cost=%u.\n", best);
    return 1;
}

static void BullpenHostSendOptimalRoute(void)
{
    int i;

    for (i = 0; i < BULLPEN_ROUTE_MAX_POINTS; i++) {
        BullpenHostWriteRoutePacket(i, bullpen_route_cells[i], 0);
    }
    BullpenHostWriteRoutePacket(BULLPEN_ROUTE_MAX_POINTS, 0, 1);
    printf("[BULLPEN HOST] Sent optimal route to FPGA.\n");
}

static void BullpenRecomputeAndSendRoute(const char *area_nibbles)
{
    int i;
    int area;

    for (i = 0; i < 100; i++) {
        area = HexToNibble(area_nibbles[i]);
        if (area < 0 || area > 9) {
            printf("\n[BULLPEN HOST] Route skipped: bad area at cell %d.\n", i);
            return;
        }
        bullpen_area_cells[i] = (alt_u8)area;
    }

    printf("[BULLPEN HOST] Solving and optimizing motor route on Nios...\n");
    if (!BullpenSolveHostBoard()) {
        printf("[BULLPEN HOST] Route skipped: Nios solver failed.\n");
        return;
    }
    if (!BullpenComputeOptimalRoute()) {
        printf("[BULLPEN HOST] Route skipped: DP failed.\n");
        return;
    }
    BullpenHostSendOptimalRoute();
}

static int BullpenHostLoadMap(const char *player_bits, const char *area_nibbles)
{
    int idx;
    int player;
    int area;

    for (idx = 0; idx < 100; idx++) {
        player = player_bits[idx] == '1';
        area = HexToNibble(area_nibbles[idx]);
        if ((player_bits[idx] != '0' && player_bits[idx] != '1') || area < 0) {
            printf("\n[BULLPEN HOST] Bad BMAP character at cell %d.\n", idx);
            return 0;
        }
        BullpenHostWriteCell(idx, player, area);
    }

    printf("\n[BULLPEN HOST] Loaded 10x10 map. Press KEY2 to start solver.\n");
#if BULLPEN_ENABLE_BLOCKING_ROUTE_OPTIMIZER
    BullpenRecomputeAndSendRoute(area_nibbles);
#else
    printf("[BULLPEN HOST] Route optimizer deferred; SW7 uses S-route until route is ready.\n");
#endif
    return 1;
}

static void BullpenHostAutoSubmitFixedMap(void)
{
    printf("\n[BULLPEN HOST] Auto generated-map submit enabled.\n");
    printf("[BULLPEN HOST] Area: %s\n", BULLPEN_TEST_AREA);
    usleep(3000 * 1000);
    printf("[BULLPEN HOST] Auto-submitting generated 10x10 map now.\n");
    BullpenHostLoadMap(BULLPEN_TEST_PLAYERS, BULLPEN_TEST_AREA);
}

static int BullpenHostTryParseBuffer(char *line, int *used)
{
    char *cmd;
    char *player_bits;
    char *area_nibbles;
    int idx;

    cmd = strstr(line, "BMAP");
    if (cmd == NULL) {
        return 0;
    }

    player_bits = cmd + 4;
    while (*player_bits == ' ' || *player_bits == '\t') {
        player_bits++;
    }

    for (idx = 0; idx < 100; idx++) {
        if (player_bits[idx] != '0' && player_bits[idx] != '1') {
            return 0;
        }
    }

    area_nibbles = player_bits + 100;
    while (*area_nibbles == ' ' || *area_nibbles == '\t') {
        area_nibbles++;
    }

    for (idx = 0; idx < 100; idx++) {
        if (HexToNibble(area_nibbles[idx]) < 0) {
            return 0;
        }
    }

    printf("\n[BULLPEN HOST] BMAP parsed from streaming buffer.\n");
    BullpenHostLoadMap(player_bits, area_nibbles);
    *used = 0;
    line[0] = '\0';
    return 1;
}

static void BullpenHostHandleCommand(char *line)
{
    char *cmd;
    char *arg0;
    char *arg1;

    cmd = strtok(line, " \t\r\n");
    arg0 = strtok(NULL, " \t\r\n");
    arg1 = strtok(NULL, " \t\r\n");

    if (cmd == NULL) {
        return;
    }

    if (strcmp(cmd, "BMAP") != 0) {
        return;
    }

    if (arg0 == NULL || arg1 == NULL) {
        printf("\n[BULLPEN HOST] BMAP needs 100 player bits and 100 area nibbles.\n");
        return;
    }
    if (strlen(arg0) != 100 || strlen(arg1) != 100) {
        printf("\n[BULLPEN HOST] Bad BMAP length.\n");
        return;
    }

    printf("\n[BULLPEN HOST] BMAP parsed from line.\n");
    BullpenHostLoadMap(arg0, arg1);
}

static void BullpenHostPollInput(void)
{
    static char line[512];
    static int used = 0;
    static int rx_started = 0;
    char ch;

    while (read(0, &ch, 1) > 0) {
        if (!rx_started) {
            printf("\n[BULLPEN HOST] RX byte stream started.\n");
            rx_started = 1;
        }
        if (ch == '\r' || ch == '\n') {
            line[used] = '\0';
            printf("\n[BULLPEN HOST] RX line length %d.\n", used);
            if (used > 0) {
                BullpenHostHandleCommand(line);
            }
            used = 0;
            rx_started = 0;
        } else if (used < (int)sizeof(line) - 1) {
            line[used++] = ch;
            line[used] = '\0';
            if ((used & 0x0f) == 0) {
                printf("\n[BULLPEN HOST] RX buffered %d bytes.\n", used);
            }
            BullpenHostTryParseBuffer(line, &used);
        } else {
            used = 0;
            printf("\n[BULLPEN HOST] Input line too long; discarded.\n");
        }
    }
}
//--------------------------------------
//----------clear screen----------------
void Vga_clear_screen(base)
{
    alt_u16 x_col,y_col;
    for(y_col=0;y_col<VGA_HEIGHT;y_col++)
      {
        for(x_col=0;x_col<VGA_WIDTH;x_col++)
        {
            Vga_Clr_Pixel(base,x_col,y_col);
        }
      }
}

//----------------------------------------------------------------------------------------//
//
//                                Main function
//
//----------------------------------------------------------------------------------------//
int main(void)
{
    alt_u16 intStat;
    alt_u16 usb_ctl_val;
    static alt_u16 ctl_reg = 0;
    static alt_u16 no_device = 0;
    alt_u16 fs_device = 0;
    int button_value;
    alt_u16 px = 320;
    alt_u16 py = 240; 
    alt_u16 last_print_px = 65535;
    alt_u16 last_print_py = 65535;
    signed char  dx = 0;
    signed char  dy = 0; 
    alt_u8  pbutton = 0;
    alt_u8  last_pbutton = 0;
    alt_u8  last_print_button = 255;
    alt_u8 toggle=0;
    alt_u8 data_size;
    int host_idle_ticks = 0;

    setvbuf(stdout, NULL, _IONBF, 0);
    fcntl(0, F_SETFL, O_NONBLOCK);
    usleep(5000 * 1000);
    printf("\n[BULLPEN HOST] Ready for BMAP commands.\n");
    BullpenHostAutoSubmitFixedMap();
    if (IORD(SW_BASE, 0) & 0x20000) {
        printf("[BULLPEN HOST] SW17 host-only mode: LCD/USB init skipped.\n");
        while (1) {
            BullpenHostPollInput();
            if (++host_idle_ticks >= 200) {
                printf("[BULLPEN HOST] Waiting for BMAP...\n");
                host_idle_ticks = 0;
            }
            usleep(10 * 1000);
        }
    }
    
    //VGA display initial
    
    VGA_Ctrl_Reg vga_ctrl_set;

    vga_ctrl_set.VGA_Ctrl_Flags.RED_ON    = 1;
    vga_ctrl_set.VGA_Ctrl_Flags.GREEN_ON  = 1;
    vga_ctrl_set.VGA_Ctrl_Flags.BLUE_ON   = 1;
    vga_ctrl_set.VGA_Ctrl_Flags.CURSOR_ON = 1;

    Vga_Write_Ctrl(VPG_BASE, vga_ctrl_set.Value);
    Vga_clear_screen(VPG_BASE); //clear the screen
    Set_Pixel_On_Color(512,512,512);
    Set_Pixel_Off_Color(0,0,0);
    Set_Cursor_Color(0,1023,0);
    LCD_Test();

    //----------------------------------------SIE1 initial---------------------------------------------------//
USB_HOT_PLUG:
    UsbSoftReset();
    UsbWrite (HPI_SIE1_MSG_ADR, 0);
    UsbWrite (HOST1_STAT_REG, 0xFFFF);
              
    /* Set HUSB_pEOT time */
    UsbWrite(HUSB_pEOT, 600); // adjust the according to your USB device speed
     
    usb_ctl_val = SOFEOP1_TO_CPU_EN | RESUME1_TO_HPI_EN;// | SOFEOP1_TO_HPI_EN;
    UsbWrite(HPI_IRQ_ROUTING_REG, usb_ctl_val);
    
    intStat = A_CHG_IRQ_EN | SOF_EOP_IRQ_EN ;
    UsbWrite(HOST1_IRQ_EN_REG, intStat); 

    UsbWrite(COMM_R0,0x0000);//reset time 
    UsbWrite(COMM_R1,0x0000);  //port number
    UsbWrite(COMM_R2,0x0000);  //r1
    UsbWrite(COMM_R3,0x0000);  //r1
    UsbWrite(COMM_R4,0x0000);  //r1
    UsbWrite(COMM_R5,0x0000);  //r1
    UsbWrite(COMM_R6,0x0000);  //r1
    UsbWrite(COMM_R7,0x0000);  //r1
    UsbWrite(COMM_R8,0x0000);  //r1
    UsbWrite(COMM_R9,0x0000);  //r1
    UsbWrite(COMM_R10,0x0000);  //r1
    UsbWrite(COMM_R11,0x0000);  //r1
    UsbWrite(COMM_R12,0x0000);  //r1
    UsbWrite(COMM_R13,0x0000);  //r1    
    UsbWrite(COMM_INT_NUM,HUSB_SIE1_INIT_INT); //HUSB_SIE1_INIT_INT
    IOWR(CY7C67200_BASE,HPI_MAILBOX,0xCE01);
     
    while (!(IORD(CY7C67200_BASE,HPI_STATUS) & 0xFFFF) )  //read sie1 msg register
    {
    }
    while (IORD(CY7C67200_BASE,HPI_MAILBOX) != COMM_ACK) 
    {
        printf("[ERROR]:routine mailbox data is %x\n",IORD(CY7C67200_BASE,HPI_MAILBOX));
        goto USB_HOT_PLUG;
    }
    
  
    //usleep(30*1000);    
    UsbWrite(COMM_INT_NUM,HUSB_RESET_INT); //husb reset
    UsbWrite(COMM_R0,0x003c);//reset time 
    UsbWrite(COMM_R1,0x0000);  //port number
    UsbWrite(COMM_R2,0x0000);  //r1
    UsbWrite(COMM_R3,0x0000);  //r1
    UsbWrite(COMM_R4,0x0000);  //r1
    UsbWrite(COMM_R5,0x0000);  //r1
    UsbWrite(COMM_R6,0x0000);  //r1
    UsbWrite(COMM_R7,0x0000);  //r1
    UsbWrite(COMM_R8,0x0000);  //r1
    UsbWrite(COMM_R9,0x0000);  //r1
    UsbWrite(COMM_R10,0x0000);  //r1
    UsbWrite(COMM_R11,0x0000);  //r1
    UsbWrite(COMM_R12,0x0000);  //r1
    UsbWrite(COMM_R13,0x0000);  //r1    

    IOWR(CY7C67200_BASE,HPI_MAILBOX,0xCE01);
  
    while (IORD(CY7C67200_BASE,HPI_MAILBOX) != COMM_ACK) 
    {
        printf("[ERROR]:routine mailbox data is %x\n",IORD(CY7C67200_BASE,HPI_MAILBOX));
        goto USB_HOT_PLUG;
    }

    //usleep(30*1000);    
    ctl_reg = USB1_CTL_REG;
    no_device = (A_DP_STAT | A_DM_STAT);
    fs_device = A_DP_STAT;
    
    usb_ctl_val = UsbRead(ctl_reg);
   
    if (!(usb_ctl_val & no_device))
    {
      printf("\n[INFO]: no device is present in SIE1!\n");
      printf("[INFO]: please insert a USB mouse in SIE1!\n");
      while (!(usb_ctl_val & no_device))
      {
       
         usb_ctl_val = UsbRead(ctl_reg);
         if(usb_ctl_val & no_device)
           goto USB_HOT_PLUG;
       
         usleep(2000);
      }
    }
    else
    {
        /* check for low speed or full speed by reading D+ and D- lines */    
        if (usb_ctl_val & fs_device)
        {
            printf("[INFO]: full speed device\n");
            
        }
        else
        {
            printf("[INFO]: low speed device\n");            
            
        }
    }
    

    //printf("[SIE1 INIT]:USB 1 Control Register reg is %x\n",UsbRead(0xC08A));
    
    //------------------------------------------------------set address -----------------------------------------------------------------
    //the starting address
    IOWR(CY7C67200_BASE,HPI_ADDR,0x0500); //the start address       
    IOWR(CY7C67200_BASE,HPI_DATA,0x050C); 
    IOWR(CY7C67200_BASE,HPI_DATA,0x0008); //4 port number
    IOWR(CY7C67200_BASE,HPI_DATA,0x00D0);
    IOWR(CY7C67200_BASE,HPI_DATA,0x0001);
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);
    IOWR(CY7C67200_BASE,HPI_DATA,0x0514);
    
    //td content 4 bytes
    IOWR(CY7C67200_BASE,HPI_DATA,0x0500);
    IOWR(CY7C67200_BASE,HPI_DATA,0x0002);//device address   
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000);
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000);
    
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000); //don't care
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000);//port number
    IOWR(CY7C67200_BASE,HPI_DATA,0x0090);//device address
    IOWR(CY7C67200_BASE,HPI_DATA,0x0041);
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000);
     
    UsbWrite(HUSB_SIE1_pCurrentTDPtr,0x0500); //HUSB_SIE1_pCurrentTDPtr
    
   
    while (!(IORD(CY7C67200_BASE,HPI_STATUS) & HPI_STATUS_SIE1msg_FLAG) )  //read sie1 msg register
    {
        //the starting address
           IOWR(CY7C67200_BASE,HPI_ADDR,0x0500); //the start address       
           IOWR(CY7C67200_BASE,HPI_DATA,0x050C); 
           IOWR(CY7C67200_BASE,HPI_DATA,0x0008); //4 port number
           IOWR(CY7C67200_BASE,HPI_DATA,0x00D0);
           IOWR(CY7C67200_BASE,HPI_DATA,0x0001);
           IOWR(CY7C67200_BASE,HPI_DATA,0x0013);
           IOWR(CY7C67200_BASE,HPI_DATA,0x0514); 
    
           //td content 4 bytes
           IOWR(CY7C67200_BASE,HPI_DATA,0x0500);
           IOWR(CY7C67200_BASE,HPI_DATA,0x0002);//device address   
           IOWR(CY7C67200_BASE,HPI_DATA,0x0000);
           IOWR(CY7C67200_BASE,HPI_DATA,0x0000);
           //IN 
           IOWR(CY7C67200_BASE,HPI_DATA,0x0000); //don't care
           IOWR(CY7C67200_BASE,HPI_DATA,0x0000);//port number
           IOWR(CY7C67200_BASE,HPI_DATA,0x0090);//device address
           IOWR(CY7C67200_BASE,HPI_DATA,0x0041);
           IOWR(CY7C67200_BASE,HPI_DATA,0x0013);
           IOWR(CY7C67200_BASE,HPI_DATA,0x0000);
        
           UsbWrite(HUSB_SIE1_pCurrentTDPtr,0x0500); //HUSB_SIE1_pCurrentTDPtr 
           usleep(10*1000);
    }
    
    //UsbRead(0x01B8);
    usb_ctl_val = UsbRead(HPI_SIE1_MSG_ADR);
    UsbWrite(HPI_SIE1_MSG_ADR, 0);
    while (usb_ctl_val != 0x1000)  //read sie1 msg register
    {
       if(usb_ctl_val == 0x000)
       {
       }
       else
       {
        printf("[SIE1 MSG]:SIE1 msg reg is %x\n",usb_ctl_val);
       }
       usb_ctl_val = UsbRead(HPI_SIE1_MSG_ADR);
       UsbWrite(HPI_SIE1_MSG_ADR, 0);
       //goto USB_HOT_PLUG;
      
    }

    IOWR(CY7C67200_BASE,HPI_ADDR,0x0506);
    printf("[ENUM PROCESS]:step 3 TD Status Byte is %x\n",IORD(CY7C67200_BASE,HPI_DATA));
    
    IOWR(CY7C67200_BASE,HPI_ADDR,0x0508);
    usb_ctl_val = IORD(CY7C67200_BASE,HPI_DATA);
    printf("[ENUM PROCESS]:step 3 TD Control Byte is %x\n",usb_ctl_val);
    while (usb_ctl_val != 0x03) 
    {
       IORD(CY7C67200_BASE,HPI_STATUS);
       if(UsbRead(HPI_SIE1_MSG_ADR) == 0x1000)
       {
           UsbWrite(HPI_SIE1_MSG_ADR, 0);
           
           while (!(IORD(CY7C67200_BASE,HPI_STATUS) & HPI_STATUS_SIE1msg_FLAG) )  //read sie1 msg register
           {
           }
        }
           //usleep(1000);
           IOWR(CY7C67200_BASE,HPI_ADDR,0x0508);
           usb_ctl_val = IORD(CY7C67200_BASE,HPI_DATA); 
           
           goto USB_HOT_PLUG;
    }    
       
    printf("------------[ENUM PROCESS]:set address pass!---------------\n");
    
    
    //-------------------------------get device descriptor-1 -----------------------------------//
    //the starting address
    IOWR(CY7C67200_BASE,HPI_ADDR,0x0500); //the start address       
    IOWR(CY7C67200_BASE,HPI_DATA,0x050C); 
    IOWR(CY7C67200_BASE,HPI_DATA,0x0008); //4 port number
    IOWR(CY7C67200_BASE,HPI_DATA,0x02D0); //device address
    IOWR(CY7C67200_BASE,HPI_DATA,0x0001);
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);
    IOWR(CY7C67200_BASE,HPI_DATA,0x0514);
    
    //td content 4 bytes
    IOWR(CY7C67200_BASE,HPI_DATA,0x0680);//c
    IOWR(CY7C67200_BASE,HPI_DATA,0x0100);
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000);
    IOWR(CY7C67200_BASE,HPI_DATA,0x0008);
    
    //data phase IN
    IOWR(CY7C67200_BASE,HPI_DATA,0x052C); //
    IOWR(CY7C67200_BASE,HPI_DATA,0x0008);//
    IOWR(CY7C67200_BASE,HPI_DATA,0x0290);//
    IOWR(CY7C67200_BASE,HPI_DATA,0x0041);
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);
    IOWR(CY7C67200_BASE,HPI_DATA,0x0520);
    
//    //status phase
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000); //don't care
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000);//port number
    IOWR(CY7C67200_BASE,HPI_DATA,0x0210);//device address
    IOWR(CY7C67200_BASE,HPI_DATA,0x0041);
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000);
    
     
    UsbWrite(HUSB_SIE1_pCurrentTDPtr,0x0500); //HUSB_SIE1_pCurrentTDPtr
    
   //usleep(10*1000);
    while (!(IORD(CY7C67200_BASE,HPI_STATUS) & HPI_STATUS_SIE1msg_FLAG) )  //read sie1 msg register
    {
    //the starting address
    IOWR(CY7C67200_BASE,HPI_ADDR,0x0500); //the start address       
    IOWR(CY7C67200_BASE,HPI_DATA,0x050C); 
    IOWR(CY7C67200_BASE,HPI_DATA,0x0008); //4 port number
    IOWR(CY7C67200_BASE,HPI_DATA,0x02D0); //device address
    IOWR(CY7C67200_BASE,HPI_DATA,0x0001);
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);
    IOWR(CY7C67200_BASE,HPI_DATA,0x0514);
    
    //td content 4 bytes
    IOWR(CY7C67200_BASE,HPI_DATA,0x0680);
    IOWR(CY7C67200_BASE,HPI_DATA,0x0100);
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000);
    IOWR(CY7C67200_BASE,HPI_DATA,0x0008);
    
    //data phase IN
    IOWR(CY7C67200_BASE,HPI_DATA,0x052C); //
    IOWR(CY7C67200_BASE,HPI_DATA,0x0008);//
    IOWR(CY7C67200_BASE,HPI_DATA,0x0290);//
    IOWR(CY7C67200_BASE,HPI_DATA,0x0041);
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);
    IOWR(CY7C67200_BASE,HPI_DATA,0x0520);
    
//    //status phase
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000); //don't care
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000);//port number
    IOWR(CY7C67200_BASE,HPI_DATA,0x0210);//device address
    IOWR(CY7C67200_BASE,HPI_DATA,0x0041);
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000);
    
     
    UsbWrite(HUSB_SIE1_pCurrentTDPtr,0x0500); //HUSB_SIE1_pCurrentTDPtr
    usleep(10*1000);
    }
    
    //UsbRead(0x01B8);
    usb_ctl_val = UsbRead(HPI_SIE1_MSG_ADR);
    UsbWrite(HPI_SIE1_MSG_ADR, 0);
    while (usb_ctl_val != 0x1000)  //read sie1 msg register
    {
       if(usb_ctl_val == 0x000)
       {
       }
       else
       {
        printf("[SIE1 MSG]:SIE1 msg reg is %x\n",usb_ctl_val);
       }
       usb_ctl_val = UsbRead(HPI_SIE1_MSG_ADR);
       UsbWrite(HPI_SIE1_MSG_ADR, 0);
      
    }

    IOWR(CY7C67200_BASE,HPI_ADDR,0x0506);
    printf("[ENUM PROCESS]:step 4 TD Status Byte is %x\n",IORD(CY7C67200_BASE,HPI_DATA));
    
    IOWR(CY7C67200_BASE,HPI_ADDR,0x0508);
    usb_ctl_val = IORD(CY7C67200_BASE,HPI_DATA);
    printf("[ENUM PROCESS]:step 4 TD Control Byte is %x\n",usb_ctl_val);
    while (usb_ctl_val != 0x03) 
    {
       IORD(CY7C67200_BASE,HPI_STATUS);
       if(UsbRead(HPI_SIE1_MSG_ADR) == 0x1000)
       {
           UsbWrite(HPI_SIE1_MSG_ADR, 0);
           
           while (!(IORD(CY7C67200_BASE,HPI_STATUS) & HPI_STATUS_SIE1msg_FLAG) )  //read sie1 msg register
           {
           }
        }
           //usleep(1000);
           IOWR(CY7C67200_BASE,HPI_ADDR,0x0508);
           usb_ctl_val = IORD(CY7C67200_BASE,HPI_DATA); 
    }    
       
    printf("---------------[ENUM PROCESS]:get device descriptor-1 pass!-----------------\n");
    
    
    //--------------------------------get device descriptor-1---------------------------------------------//
    //get device descriptor
    //the starting address
    IOWR(CY7C67200_BASE,HPI_ADDR,0x0500); //the start address       
    IOWR(CY7C67200_BASE,HPI_DATA,0x050C); 
    IOWR(CY7C67200_BASE,HPI_DATA,0x0008); //4 port number
    IOWR(CY7C67200_BASE,HPI_DATA,0x02D0); //device address
    IOWR(CY7C67200_BASE,HPI_DATA,0x0001);
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);
    IOWR(CY7C67200_BASE,HPI_DATA,0x0514);
    
    //td content 4 bytes
    IOWR(CY7C67200_BASE,HPI_DATA,0x0680);//c
    IOWR(CY7C67200_BASE,HPI_DATA,0x0100);//e
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000);//0
    IOWR(CY7C67200_BASE,HPI_DATA,0x0012);//2
    
    //data phase IN-1
    IOWR(CY7C67200_BASE,HPI_DATA,0x0544); //514
    IOWR(CY7C67200_BASE,HPI_DATA,0x0008);//6
    IOWR(CY7C67200_BASE,HPI_DATA,0x0290);//8
    IOWR(CY7C67200_BASE,HPI_DATA,0x0041);//a
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);//c
    IOWR(CY7C67200_BASE,HPI_DATA,0x0520);//e
    
    //data phase IN-2
    IOWR(CY7C67200_BASE,HPI_DATA,0x054c); //520
    IOWR(CY7C67200_BASE,HPI_DATA,0x0008);//2
    IOWR(CY7C67200_BASE,HPI_DATA,0x0290);//4
    IOWR(CY7C67200_BASE,HPI_DATA,0x0001);//6 //data0
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);//8
    IOWR(CY7C67200_BASE,HPI_DATA,0x052c);//a
    
    //data phase IN-3
    IOWR(CY7C67200_BASE,HPI_DATA,0x0554); //c
    IOWR(CY7C67200_BASE,HPI_DATA,0x0002);//e
    IOWR(CY7C67200_BASE,HPI_DATA,0x0290);//530
    IOWR(CY7C67200_BASE,HPI_DATA,0x0041);//2
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);//4
    IOWR(CY7C67200_BASE,HPI_DATA,0x0538);//6
    
    //status phase
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000); //538
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000);//a
    IOWR(CY7C67200_BASE,HPI_DATA,0x0210);//c
    IOWR(CY7C67200_BASE,HPI_DATA,0x0041);//e
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);//540
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000);//2
     
    UsbWrite(HUSB_SIE1_pCurrentTDPtr,0x0500); //HUSB_SIE1_pCurrentTDPtr
    
    //usleep(100*1000);
    //if no message
    while (!(IORD(CY7C67200_BASE,HPI_STATUS) & HPI_STATUS_SIE1msg_FLAG) )  //read sie1 msg register
    {
        //resend the get device descriptor
        //get device descriptor

    //the starting address
    IOWR(CY7C67200_BASE,HPI_ADDR,0x0500); //the start address       
    IOWR(CY7C67200_BASE,HPI_DATA,0x050C); 
    IOWR(CY7C67200_BASE,HPI_DATA,0x0008); //4 port number
    IOWR(CY7C67200_BASE,HPI_DATA,0x02D0); //device address
    IOWR(CY7C67200_BASE,HPI_DATA,0x0001);
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);
    IOWR(CY7C67200_BASE,HPI_DATA,0x0514);
    
    //td content 4 bytes
    IOWR(CY7C67200_BASE,HPI_DATA,0x0680);//c
    IOWR(CY7C67200_BASE,HPI_DATA,0x0100);//e
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000);//0
    IOWR(CY7C67200_BASE,HPI_DATA,0x0012);//2
    
    //data phase IN-1
    IOWR(CY7C67200_BASE,HPI_DATA,0x0544); //514
    IOWR(CY7C67200_BASE,HPI_DATA,0x0008);//6
    IOWR(CY7C67200_BASE,HPI_DATA,0x0290);//8
    IOWR(CY7C67200_BASE,HPI_DATA,0x0041);//a
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);//c
    IOWR(CY7C67200_BASE,HPI_DATA,0x0520);//e
    
    //data phase IN-2
    IOWR(CY7C67200_BASE,HPI_DATA,0x054c); //520
    IOWR(CY7C67200_BASE,HPI_DATA,0x0008);//2
    IOWR(CY7C67200_BASE,HPI_DATA,0x0290);//4
    IOWR(CY7C67200_BASE,HPI_DATA,0x0001);//6
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);//8
    IOWR(CY7C67200_BASE,HPI_DATA,0x052c);//a
    
    //data phase IN-3
    IOWR(CY7C67200_BASE,HPI_DATA,0x0554); //c
    IOWR(CY7C67200_BASE,HPI_DATA,0x0002);//e
    IOWR(CY7C67200_BASE,HPI_DATA,0x0290);//530
    IOWR(CY7C67200_BASE,HPI_DATA,0x0041);//2
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);//4
    IOWR(CY7C67200_BASE,HPI_DATA,0x0538);//6
    
    //status phase
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000); //538
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000);//a
    IOWR(CY7C67200_BASE,HPI_DATA,0x0210);//c
    IOWR(CY7C67200_BASE,HPI_DATA,0x0041);//e
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);//540
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000);//2
    
     
    UsbWrite(HUSB_SIE1_pCurrentTDPtr,0x0500); //HUSB_SIE1_pCurrentTDPtr
    usleep(10*1000);
    }
    
    //UsbRead(0x01B8);
    usb_ctl_val = UsbRead(HPI_SIE1_MSG_ADR);
    UsbWrite(HPI_SIE1_MSG_ADR, 0);
    while (usb_ctl_val != 0x1000)  //read sie1 msg register
    {
       if(usb_ctl_val == 0x000)
       {
       }
       else
       {
        printf("[SIE1 MSG]:SIE1 msg reg is %x\n",usb_ctl_val);
       }
       usb_ctl_val = UsbRead(HPI_SIE1_MSG_ADR);
       UsbWrite(HPI_SIE1_MSG_ADR, 0);
      
    }

    IOWR(CY7C67200_BASE,HPI_ADDR,0x0506);
    printf("[ENUM PROCESS]:step 4 TD Status Byte is %x\n",IORD(CY7C67200_BASE,HPI_DATA));
    
    IOWR(CY7C67200_BASE,HPI_ADDR,0x0508);
    usb_ctl_val = IORD(CY7C67200_BASE,HPI_DATA);
    printf("[ENUM PROCESS]:step 4 TD Control Byte is %x\n",usb_ctl_val);
    while (usb_ctl_val != 0x03) 
    {
       IORD(CY7C67200_BASE,HPI_STATUS);
       if(UsbRead(HPI_SIE1_MSG_ADR) == 0x1000)
       {
           UsbWrite(HPI_SIE1_MSG_ADR, 0);
                   
           while (!(IORD(CY7C67200_BASE,HPI_STATUS) & HPI_STATUS_SIE1msg_FLAG) )  //read sie1 msg register
           {
            
           }
        }
           //usleep(1000);
           IOWR(CY7C67200_BASE,HPI_ADDR,0x0508);
           usb_ctl_val = IORD(CY7C67200_BASE,HPI_DATA); 
    }    
       
    printf("------------[ENUM PROCESS]:get device descriptor-2 pass!--------------\n");

//    IOWR(CY7C67200_BASE,HPI_ADDR,0x0554); //the start address
//    printf("\n[ENUM PROCESS]:TD rec data8 is %x\n",IORD(CY7C67200_BASE,HPI_DATA));
    
    //-----------------------------------get configuration descriptor -1 ----------------------------------//
    //usleep(1000);
    //the starting address
    IOWR(CY7C67200_BASE,HPI_ADDR,0x0500); //the start address       
    IOWR(CY7C67200_BASE,HPI_DATA,0x050C); 
    IOWR(CY7C67200_BASE,HPI_DATA,0x0008); //4 port number
    IOWR(CY7C67200_BASE,HPI_DATA,0x02D0); //device address
    IOWR(CY7C67200_BASE,HPI_DATA,0x0001);
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);
    IOWR(CY7C67200_BASE,HPI_DATA,0x0514);
    
    //td content 4 bytes
    IOWR(CY7C67200_BASE,HPI_DATA,0x0680);//c
    IOWR(CY7C67200_BASE,HPI_DATA,0x0200);//e
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000);//0
    IOWR(CY7C67200_BASE,HPI_DATA,0x0009);//2
    
    //data phase IN-1
    IOWR(CY7C67200_BASE,HPI_DATA,0x0544); //514
    IOWR(CY7C67200_BASE,HPI_DATA,0x0008);//6
    IOWR(CY7C67200_BASE,HPI_DATA,0x0290);//8
    IOWR(CY7C67200_BASE,HPI_DATA,0x0041);//a
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);//c
    IOWR(CY7C67200_BASE,HPI_DATA,0x0520);//e
    
    //data phase IN-2
    IOWR(CY7C67200_BASE,HPI_DATA,0x054c); //520
    IOWR(CY7C67200_BASE,HPI_DATA,0x0001);//2
    IOWR(CY7C67200_BASE,HPI_DATA,0x0290);//4
    IOWR(CY7C67200_BASE,HPI_DATA,0x0001);//6 //data0
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);//8
    IOWR(CY7C67200_BASE,HPI_DATA,0x052c);//a
    
    //status phase
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000); //52c
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000);//e
    IOWR(CY7C67200_BASE,HPI_DATA,0x0210);//530
    IOWR(CY7C67200_BASE,HPI_DATA,0x0041);//2
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);//4
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000);//6
     
    UsbWrite(HUSB_SIE1_pCurrentTDPtr,0x0500); //HUSB_SIE1_pCurrentTDPtr
    
   //usleep(10*1000);
   //if no message
    while (!(IORD(CY7C67200_BASE,HPI_STATUS) & HPI_STATUS_SIE1msg_FLAG) )  //read sie1 msg register
    {
        //resend the get device descriptor
        //get device descriptor

    //the starting address
    IOWR(CY7C67200_BASE,HPI_ADDR,0x0500); //the start address       
    IOWR(CY7C67200_BASE,HPI_DATA,0x050C); 
    IOWR(CY7C67200_BASE,HPI_DATA,0x0008); //4 port number
    IOWR(CY7C67200_BASE,HPI_DATA,0x02D0); //device address
    IOWR(CY7C67200_BASE,HPI_DATA,0x0001);
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);
    IOWR(CY7C67200_BASE,HPI_DATA,0x0514);
    
    //td content 4 bytes
    IOWR(CY7C67200_BASE,HPI_DATA,0x0680);//c
    IOWR(CY7C67200_BASE,HPI_DATA,0x0200);//e
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000);//0
    IOWR(CY7C67200_BASE,HPI_DATA,0x0009);//2
    
    //data phase IN-1
    IOWR(CY7C67200_BASE,HPI_DATA,0x0544); //514
    IOWR(CY7C67200_BASE,HPI_DATA,0x0008);//6
    IOWR(CY7C67200_BASE,HPI_DATA,0x0290);//8
    IOWR(CY7C67200_BASE,HPI_DATA,0x0041);//a
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);//c
    IOWR(CY7C67200_BASE,HPI_DATA,0x0520);//e
    
    //data phase IN-2
    IOWR(CY7C67200_BASE,HPI_DATA,0x054c); //520
    IOWR(CY7C67200_BASE,HPI_DATA,0x0001);//2
    IOWR(CY7C67200_BASE,HPI_DATA,0x0290);//4
    IOWR(CY7C67200_BASE,HPI_DATA,0x0001);//6 //data0
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);//8
    IOWR(CY7C67200_BASE,HPI_DATA,0x052c);//a
    
    //status phase
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000); //52c
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000);//e
    IOWR(CY7C67200_BASE,HPI_DATA,0x0210);//530
    IOWR(CY7C67200_BASE,HPI_DATA,0x0041);//2
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);//4
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000);//6
     
    UsbWrite(HUSB_SIE1_pCurrentTDPtr,0x0500); //HUSB_SIE1_pCurrentTDPtr
    usleep(10*1000);
    }
    
    usb_ctl_val = UsbRead(HPI_SIE1_MSG_ADR);
    UsbWrite(HPI_SIE1_MSG_ADR, 0);
    while (usb_ctl_val != 0x1000)  //read sie1 msg register
    {
       if(usb_ctl_val == 0x000)
       {
       }
       else
       {
        printf("[SIE1 MSG]:SIE1 msg reg is %x\n",usb_ctl_val);
       }
       usb_ctl_val = UsbRead(HPI_SIE1_MSG_ADR);
       UsbWrite(HPI_SIE1_MSG_ADR, 0);
      
    }

    IOWR(CY7C67200_BASE,HPI_ADDR,0x0506);
    printf("[ENUM PROCESS]:step 5 TD Status Byte is %x\n",IORD(CY7C67200_BASE,HPI_DATA));
    
    IOWR(CY7C67200_BASE,HPI_ADDR,0x0508);
    usb_ctl_val = IORD(CY7C67200_BASE,HPI_DATA);
    printf("[ENUM PROCESS]:step 5 TD Control Byte is %x\n",usb_ctl_val);
    while (usb_ctl_val != 0x03) 
    {
       IORD(CY7C67200_BASE,HPI_STATUS);
       if(UsbRead(HPI_SIE1_MSG_ADR) == 0x1000)
       {
           UsbWrite(HPI_SIE1_MSG_ADR, 0);
                   
           while (!(IORD(CY7C67200_BASE,HPI_STATUS) & HPI_STATUS_SIE1msg_FLAG) )  //read sie1 msg register
           {
            
           }
        }
           //usleep(1000);
           IOWR(CY7C67200_BASE,HPI_ADDR,0x0508);
           usb_ctl_val = IORD(CY7C67200_BASE,HPI_DATA); 
    }    
    printf("------------[ENUM PROCESS]:get configuration descriptor-1 pass------------\n");
    
    //-----------------------------------get configuration descriptor-2------------------------------------//
    //get device descriptor
    //the starting address
    IOWR(CY7C67200_BASE,HPI_ADDR,0x0500); //the start address       
    IOWR(CY7C67200_BASE,HPI_DATA,0x050C); 
    IOWR(CY7C67200_BASE,HPI_DATA,0x0008); //4 port number
    IOWR(CY7C67200_BASE,HPI_DATA,0x02D0); //device address
    IOWR(CY7C67200_BASE,HPI_DATA,0x0001);
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);
    IOWR(CY7C67200_BASE,HPI_DATA,0x0514);
    
    //td content 4 bytes
    IOWR(CY7C67200_BASE,HPI_DATA,0x0680);//c
    IOWR(CY7C67200_BASE,HPI_DATA,0x0200);//e //config 
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000);//0
    IOWR(CY7C67200_BASE,HPI_DATA,0x00FF);//2
    
    //data phase IN-1
    IOWR(CY7C67200_BASE,HPI_DATA,0x055c); //514
    IOWR(CY7C67200_BASE,HPI_DATA,0x0008);//6
    IOWR(CY7C67200_BASE,HPI_DATA,0x0290);//8
    IOWR(CY7C67200_BASE,HPI_DATA,0x0041);//a
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);//c
    IOWR(CY7C67200_BASE,HPI_DATA,0x0520);//e
    
    //data phase IN-2
    IOWR(CY7C67200_BASE,HPI_DATA,0x0564); //520
    IOWR(CY7C67200_BASE,HPI_DATA,0x0008);//2
    IOWR(CY7C67200_BASE,HPI_DATA,0x0290);//4
    IOWR(CY7C67200_BASE,HPI_DATA,0x0001);//6 //data0
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);//8
    IOWR(CY7C67200_BASE,HPI_DATA,0x052c);//a
    
    //data phase IN-3
    IOWR(CY7C67200_BASE,HPI_DATA,0x056c); //52c
    IOWR(CY7C67200_BASE,HPI_DATA,0x0008);//e
    IOWR(CY7C67200_BASE,HPI_DATA,0x0290);//530
    IOWR(CY7C67200_BASE,HPI_DATA,0x0041);//2
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);//4
    IOWR(CY7C67200_BASE,HPI_DATA,0x0538);//6
    
    //data phase IN-4
    IOWR(CY7C67200_BASE,HPI_DATA,0x0574); //538
    IOWR(CY7C67200_BASE,HPI_DATA,0x0008);//a
    IOWR(CY7C67200_BASE,HPI_DATA,0x0290);//c
    IOWR(CY7C67200_BASE,HPI_DATA,0x0001);//e //data0
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);//540
    IOWR(CY7C67200_BASE,HPI_DATA,0x0544);//2
    
    //data phase IN-5
    IOWR(CY7C67200_BASE,HPI_DATA,0x057c); //544
    IOWR(CY7C67200_BASE,HPI_DATA,0x0002);//6
    IOWR(CY7C67200_BASE,HPI_DATA,0x0290);//8
    IOWR(CY7C67200_BASE,HPI_DATA,0x0041);//a //data1
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);//c
    IOWR(CY7C67200_BASE,HPI_DATA,0x0550);//e
    
    //status phase
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000); //550
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000);//2
    IOWR(CY7C67200_BASE,HPI_DATA,0x0210);//4
    IOWR(CY7C67200_BASE,HPI_DATA,0x0041);//6
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);//8
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000);//a
     
    UsbWrite(HUSB_SIE1_pCurrentTDPtr,0x0500); //HUSB_SIE1_pCurrentTDPtr
    
   usleep(100*1000);
   //if no message
    while (!(IORD(CY7C67200_BASE,HPI_STATUS) & HPI_STATUS_SIE1msg_FLAG) )  //read sie1 msg register
    {
    //the starting address
    IOWR(CY7C67200_BASE,HPI_ADDR,0x0500); //the start address       
    IOWR(CY7C67200_BASE,HPI_DATA,0x050C); 
    IOWR(CY7C67200_BASE,HPI_DATA,0x0008); //4 port number
    IOWR(CY7C67200_BASE,HPI_DATA,0x02D0); //device address
    IOWR(CY7C67200_BASE,HPI_DATA,0x0001);
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);
    IOWR(CY7C67200_BASE,HPI_DATA,0x0514);
    
    //td content 4 bytes
    IOWR(CY7C67200_BASE,HPI_DATA,0x0680);//c
    IOWR(CY7C67200_BASE,HPI_DATA,0x0200);//e //config 
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000);//0
    IOWR(CY7C67200_BASE,HPI_DATA,0x00FF);//2
    
    //data phase IN-1
    IOWR(CY7C67200_BASE,HPI_DATA,0x055c); //514
    IOWR(CY7C67200_BASE,HPI_DATA,0x0008);//6
    IOWR(CY7C67200_BASE,HPI_DATA,0x0290);//8
    IOWR(CY7C67200_BASE,HPI_DATA,0x0041);//a
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);//c
    IOWR(CY7C67200_BASE,HPI_DATA,0x0520);//e
    
    //data phase IN-2
    IOWR(CY7C67200_BASE,HPI_DATA,0x0564); //520
    IOWR(CY7C67200_BASE,HPI_DATA,0x0008);//2
    IOWR(CY7C67200_BASE,HPI_DATA,0x0290);//4
    IOWR(CY7C67200_BASE,HPI_DATA,0x0001);//6 //data0
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);//8
    IOWR(CY7C67200_BASE,HPI_DATA,0x052c);//a
    
    //data phase IN-3
    IOWR(CY7C67200_BASE,HPI_DATA,0x056c); //52c
    IOWR(CY7C67200_BASE,HPI_DATA,0x0008);//e
    IOWR(CY7C67200_BASE,HPI_DATA,0x0290);//530
    IOWR(CY7C67200_BASE,HPI_DATA,0x0041);//2
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);//4
    IOWR(CY7C67200_BASE,HPI_DATA,0x0538);//6
    
    //data phase IN-4
    IOWR(CY7C67200_BASE,HPI_DATA,0x0574); //538
    IOWR(CY7C67200_BASE,HPI_DATA,0x0008);//a
    IOWR(CY7C67200_BASE,HPI_DATA,0x0290);//c
    IOWR(CY7C67200_BASE,HPI_DATA,0x0001);//e //data0
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);//540
    IOWR(CY7C67200_BASE,HPI_DATA,0x0544);//2
    
    //data phase IN-5
    IOWR(CY7C67200_BASE,HPI_DATA,0x057c); //544
    IOWR(CY7C67200_BASE,HPI_DATA,0x0002);//6
    IOWR(CY7C67200_BASE,HPI_DATA,0x0290);//8
    IOWR(CY7C67200_BASE,HPI_DATA,0x0041);//a //data1
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);//c
    IOWR(CY7C67200_BASE,HPI_DATA,0x0550);//e
    
    //status phase
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000); //550
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000);//2
    IOWR(CY7C67200_BASE,HPI_DATA,0x0210);//4
    IOWR(CY7C67200_BASE,HPI_DATA,0x0041);//6
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);//8
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000);//a
          
    UsbWrite(HUSB_SIE1_pCurrentTDPtr,0x0500); //HUSB_SIE1_pCurrentTDPtr
    usleep(10*1000);
    }
    //UsbRead(0x01B8);
    usb_ctl_val = UsbRead(HPI_SIE1_MSG_ADR);
    UsbWrite(HPI_SIE1_MSG_ADR, 0);
    while (usb_ctl_val != 0x1000)  //read sie1 msg register
    {
       if(usb_ctl_val == 0x000)
       {
       }
       else
       {
        printf("[SIE MSG]:SIE1 msg reg is %x\n",usb_ctl_val);
       }
       usb_ctl_val = UsbRead(HPI_SIE1_MSG_ADR);
       UsbWrite(HPI_SIE1_MSG_ADR, 0);
      
    }

    IOWR(CY7C67200_BASE,HPI_ADDR,0x0506);
    printf("[ENUM PROCESS]:step 6 TD Status Byte is %x\n",IORD(CY7C67200_BASE,HPI_DATA));
    
    IOWR(CY7C67200_BASE,HPI_ADDR,0x0508);
    usb_ctl_val = IORD(CY7C67200_BASE,HPI_DATA);
    printf("[ENUM PROCESS]:step 6 TD Control Byte is %x\n",usb_ctl_val);
    while (usb_ctl_val != 0x03) 
    {
       IORD(CY7C67200_BASE,HPI_STATUS);
       if(UsbRead(HPI_SIE1_MSG_ADR) == 0x1000)
       {
           UsbWrite(HPI_SIE1_MSG_ADR, 0);
                   
           while (!(IORD(CY7C67200_BASE,HPI_STATUS) & HPI_STATUS_SIE1msg_FLAG) )  //read sie1 msg register
           {
            
           }
        }
           //usleep(1000);
           IOWR(CY7C67200_BASE,HPI_ADDR,0x0508);
           usb_ctl_val = IORD(CY7C67200_BASE,HPI_DATA); 
    }    
       
       
    printf("-----------[ENUM PROCESS]:get configuration descriptor-2 pass!------------\n");
    

    IOWR(CY7C67200_BASE,HPI_ADDR,0x056c); //the start address

    if(  ( IORD(CY7C67200_BASE,HPI_DATA) & 0x0ff)  ==0x02)
    {
         printf("\n[INFO]:check TD rec data7 \n[INFO]:Mouse Detected!!!\n\n");
    }
    else
    {
        printf("\n[INFO]:Mouse Not Detected!!! \n\n");
    }
    
    IOWR(CY7C67200_BASE,HPI_ADDR,0x057a); //the start address   
      
    data_size = (IORD(CY7C67200_BASE,HPI_DATA)>>8)&0x0ff; 
    printf("[ENUM PROCESS]:data packet size is %d\n",data_size);
    
    //------------------------------------set configuration -----------------------------------------//
    //the starting address
    IOWR(CY7C67200_BASE,HPI_ADDR,0x0500); //the start address       
    IOWR(CY7C67200_BASE,HPI_DATA,0x050C); 
    IOWR(CY7C67200_BASE,HPI_DATA,0x0008); //4 port number
    IOWR(CY7C67200_BASE,HPI_DATA,0x02D0); //port address
    IOWR(CY7C67200_BASE,HPI_DATA,0x0001);
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);
    IOWR(CY7C67200_BASE,HPI_DATA,0x0514);
    
    //td content 4 bytes
    IOWR(CY7C67200_BASE,HPI_DATA,0x0900);
    IOWR(CY7C67200_BASE,HPI_DATA,0x0001);//device address   
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000);
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000);
    //in packet
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000); //don't care
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000);//port number
    IOWR(CY7C67200_BASE,HPI_DATA,0x0290);//device address
    IOWR(CY7C67200_BASE,HPI_DATA,0x0041); //data 1
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000);
     
    UsbWrite(HUSB_SIE1_pCurrentTDPtr,0x0500); //HUSB_SIE1_pCurrentTDPtr
    //usleep(10*1000);
   
    while (!(IORD(CY7C67200_BASE,HPI_STATUS) & HPI_STATUS_SIE1msg_FLAG) )  //read sie1 msg register
    {
        IOWR(CY7C67200_BASE,HPI_ADDR,0x0500); //the start address       
        IOWR(CY7C67200_BASE,HPI_DATA,0x050C); 
        IOWR(CY7C67200_BASE,HPI_DATA,0x0008); //4 port number
        IOWR(CY7C67200_BASE,HPI_DATA,0x02D0);
        IOWR(CY7C67200_BASE,HPI_DATA,0x0001);
        IOWR(CY7C67200_BASE,HPI_DATA,0x0013);
        IOWR(CY7C67200_BASE,HPI_DATA,0x0514);
    
        //td content 4 bytes
        IOWR(CY7C67200_BASE,HPI_DATA,0x0900);
        IOWR(CY7C67200_BASE,HPI_DATA,0x0001);//device address   
        IOWR(CY7C67200_BASE,HPI_DATA,0x0000);
        IOWR(CY7C67200_BASE,HPI_DATA,0x0000);
        //in packet
        IOWR(CY7C67200_BASE,HPI_DATA,0x0000); //don't care
        IOWR(CY7C67200_BASE,HPI_DATA,0x0000);//port number
        IOWR(CY7C67200_BASE,HPI_DATA,0x0290);//device address
        IOWR(CY7C67200_BASE,HPI_DATA,0x0041); //data 1
        IOWR(CY7C67200_BASE,HPI_DATA,0x0013);
        IOWR(CY7C67200_BASE,HPI_DATA,0x0000);
        
        UsbWrite(HUSB_SIE1_pCurrentTDPtr,0x0500); //HUSB_SIE1_pCurrentTDPtr
        usleep(10*1000);
    }
    
    usb_ctl_val = UsbRead(HPI_SIE1_MSG_ADR);
    UsbWrite(HPI_SIE1_MSG_ADR, 0);
    while (usb_ctl_val != 0x1000)  //read sie1 msg register
    {
       if(usb_ctl_val == 0x000)
       {
       }
       else
       {
        printf("[SIE1 MSG]:SIE1 msg reg is %x\n",usb_ctl_val);
       }
       usb_ctl_val = UsbRead(HPI_SIE1_MSG_ADR);
       UsbWrite(HPI_SIE1_MSG_ADR, 0);
      
    }

    IOWR(CY7C67200_BASE,HPI_ADDR,0x0506);
    printf("[ENUM PROCESS]:step 7 TD Status Byte is %x\n",IORD(CY7C67200_BASE,HPI_DATA));
    
    IOWR(CY7C67200_BASE,HPI_ADDR,0x0508);
    usb_ctl_val = IORD(CY7C67200_BASE,HPI_DATA);
    printf("[ENUM PROCESS]:step 7 TD Control Byte is %x\n",usb_ctl_val);
    while (usb_ctl_val != 0x03) 
    {
       IORD(CY7C67200_BASE,HPI_STATUS);
       if(UsbRead(HPI_SIE1_MSG_ADR) == 0x1000)
       {
           UsbWrite(HPI_SIE1_MSG_ADR, 0);
           
        
           while (!(IORD(CY7C67200_BASE,HPI_STATUS) & HPI_STATUS_SIE1msg_FLAG) )  //read sie1 msg register
           {
           }
        }
           //usleep(1000);
           IOWR(CY7C67200_BASE,HPI_ADDR,0x0508);
           usb_ctl_val = IORD(CY7C67200_BASE,HPI_DATA); 
    }    
    
    printf("------------[ENUM PROCESS]:set configuration pass!-------------------\n");
    
    //----------------------------------------------classe request out ------------------------------------------//
    //the starting address
    IOWR(CY7C67200_BASE,HPI_ADDR,0x0500); //the start address       
    IOWR(CY7C67200_BASE,HPI_DATA,0x050C); 
    IOWR(CY7C67200_BASE,HPI_DATA,0x0008); //4 port number
    IOWR(CY7C67200_BASE,HPI_DATA,0x02D0); //port address
    IOWR(CY7C67200_BASE,HPI_DATA,0x0001);
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);
    IOWR(CY7C67200_BASE,HPI_DATA,0x0514);
    
    //td content 4 bytes
    IOWR(CY7C67200_BASE,HPI_DATA,0x0A21);
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000);//device address   
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000);
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000);
    //in packet
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000); //don't care
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000);//port number /data length
    IOWR(CY7C67200_BASE,HPI_DATA,0x0290);//device address
    IOWR(CY7C67200_BASE,HPI_DATA,0x0041); //data 1
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000);
     
    UsbWrite(HUSB_SIE1_pCurrentTDPtr,0x0500); //HUSB_SIE1_pCurrentTDPtr
    //usleep(10*1000);
   
    while (!(IORD(CY7C67200_BASE,HPI_STATUS) & HPI_STATUS_SIE1msg_FLAG) )  //read sie1 msg register
    {
        IOWR(CY7C67200_BASE,HPI_ADDR,0x0500); //the start address       
        IOWR(CY7C67200_BASE,HPI_DATA,0x050C); 
        IOWR(CY7C67200_BASE,HPI_DATA,0x0008); //4 port number
        IOWR(CY7C67200_BASE,HPI_DATA,0x02D0);
        IOWR(CY7C67200_BASE,HPI_DATA,0x0001);
        IOWR(CY7C67200_BASE,HPI_DATA,0x0013);
        IOWR(CY7C67200_BASE,HPI_DATA,0x0514);
    
        //td content 4 bytes
        IOWR(CY7C67200_BASE,HPI_DATA,0x0A21);
        IOWR(CY7C67200_BASE,HPI_DATA,0x0000);//device address   
        IOWR(CY7C67200_BASE,HPI_DATA,0x0000);
        IOWR(CY7C67200_BASE,HPI_DATA,0x0000);
        //in packet
        IOWR(CY7C67200_BASE,HPI_DATA,0x0000); //don't care
        IOWR(CY7C67200_BASE,HPI_DATA,0x0000);//port number
        IOWR(CY7C67200_BASE,HPI_DATA,0x0290);//device address
        IOWR(CY7C67200_BASE,HPI_DATA,0x0041); //data 1
        IOWR(CY7C67200_BASE,HPI_DATA,0x0013);
        IOWR(CY7C67200_BASE,HPI_DATA,0x0000);
        
        UsbWrite(HUSB_SIE1_pCurrentTDPtr,0x0500); //HUSB_SIE1_pCurrentTDPtr
        usleep(10*1000);
    }
    
    usb_ctl_val = UsbRead(HPI_SIE1_MSG_ADR);
    UsbWrite(HPI_SIE1_MSG_ADR, 0);
    while (usb_ctl_val != 0x1000)  //read sie1 msg register
    {
       if(usb_ctl_val == 0x000)
       {
       }
       else
       {
        printf("[SIE1 MSG]:SIE 1 msg reg is %x\n",usb_ctl_val);
       }
       usb_ctl_val = UsbRead(HPI_SIE1_MSG_ADR);
       UsbWrite(HPI_SIE1_MSG_ADR, 0);
      
    }

    IOWR(CY7C67200_BASE,HPI_ADDR,0x0506);
    printf("[ENUM PROCESS]:step 8 TD Status Byte is %x\n",IORD(CY7C67200_BASE,HPI_DATA));
    
    IOWR(CY7C67200_BASE,HPI_ADDR,0x0508);
    usb_ctl_val = IORD(CY7C67200_BASE,HPI_DATA);
    printf("[ENUM PROCESS]:step 8 TD Control Byte is %x\n",usb_ctl_val);
    while (usb_ctl_val != 0x03) 
    {
       IORD(CY7C67200_BASE,HPI_STATUS);
       if(UsbRead(HPI_SIE1_MSG_ADR) == 0x1000)
       {
           UsbWrite(HPI_SIE1_MSG_ADR, 0);
           
        
           while (!(IORD(CY7C67200_BASE,HPI_STATUS) & HPI_STATUS_SIE1msg_FLAG) )  //read sie1 msg register
           {
           }
        }
           //usleep(1000);
           IOWR(CY7C67200_BASE,HPI_ADDR,0x0508);
           usb_ctl_val = IORD(CY7C67200_BASE,HPI_DATA); 
    }    
    
    
    printf("------------[ENUM PROCESS]:classe request out pass!-------------------\n");
    
    //----------------------------------get descriptor(class 0x21) request out --------------------------------//
    //the starting address
    IOWR(CY7C67200_BASE,HPI_ADDR,0x0500); //the start address       
    IOWR(CY7C67200_BASE,HPI_DATA,0x050C); 
    IOWR(CY7C67200_BASE,HPI_DATA,0x0008); //4 port number
    IOWR(CY7C67200_BASE,HPI_DATA,0x02D0); //port address
    IOWR(CY7C67200_BASE,HPI_DATA,0x0001);
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);
    IOWR(CY7C67200_BASE,HPI_DATA,0x0514);
    
    //td content 4 bytes
    IOWR(CY7C67200_BASE,HPI_DATA,0x0681);//c
    IOWR(CY7C67200_BASE,HPI_DATA,0x2100);//e //config 
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000);//0
    IOWR(CY7C67200_BASE,HPI_DATA,0x007B);//2
    
    //data phase IN-1
    IOWR(CY7C67200_BASE,HPI_DATA,0x0544); //514
    IOWR(CY7C67200_BASE,HPI_DATA,0x0008);//6
    IOWR(CY7C67200_BASE,HPI_DATA,0x0290);//8
    IOWR(CY7C67200_BASE,HPI_DATA,0x0041);//a
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);//c
    IOWR(CY7C67200_BASE,HPI_DATA,0x0520);//e
        
    //status phase
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000); //52c
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000);//e
    IOWR(CY7C67200_BASE,HPI_DATA,0x0210);//530
    IOWR(CY7C67200_BASE,HPI_DATA,0x0041);//2
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);//4
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000);//6
     
    UsbWrite(HUSB_SIE1_pCurrentTDPtr,0x0500); //HUSB_SIE1_pCurrentTDPtr
    //usleep(10*1000);
   
    while (!(IORD(CY7C67200_BASE,HPI_STATUS) & HPI_STATUS_SIE1msg_FLAG) )  //read sie1 msg register
    {
    IOWR(CY7C67200_BASE,HPI_ADDR,0x0500); //the start address       
    IOWR(CY7C67200_BASE,HPI_DATA,0x050C); 
    IOWR(CY7C67200_BASE,HPI_DATA,0x0008); //4 port number
    IOWR(CY7C67200_BASE,HPI_DATA,0x02D0); //port address
    IOWR(CY7C67200_BASE,HPI_DATA,0x0001);
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);
    IOWR(CY7C67200_BASE,HPI_DATA,0x0514);
    
    //td content 4 bytes
    IOWR(CY7C67200_BASE,HPI_DATA,0x0681);//c
    IOWR(CY7C67200_BASE,HPI_DATA,0x2100);//e //config 
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000);//0
    IOWR(CY7C67200_BASE,HPI_DATA,0x007B);//2
    
    //data phase IN-1
    IOWR(CY7C67200_BASE,HPI_DATA,0x0544); //514
    IOWR(CY7C67200_BASE,HPI_DATA,0x0008);//6
    IOWR(CY7C67200_BASE,HPI_DATA,0x0290);//8
    IOWR(CY7C67200_BASE,HPI_DATA,0x0041);//a
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);//c
    IOWR(CY7C67200_BASE,HPI_DATA,0x0520);//e
        
    //status phase
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000); //52c
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000);//e
    IOWR(CY7C67200_BASE,HPI_DATA,0x0210);//530
    IOWR(CY7C67200_BASE,HPI_DATA,0x0041);//2
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);//4
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000);//6
        
    UsbWrite(HUSB_SIE1_pCurrentTDPtr,0x0500); //HUSB_SIE1_pCurrentTDPtr
    usleep(10*1000);
    }
    
    usb_ctl_val = UsbRead(HPI_SIE1_MSG_ADR);
    UsbWrite(HPI_SIE1_MSG_ADR, 0);
    while (usb_ctl_val != 0x1000)  //read sie1 msg register
    {
       if(usb_ctl_val == 0x000)
       {
       }
       else
       {
        printf("[SIE MSG]:SIE 1 msg reg is %x\n",usb_ctl_val);
       }
       usb_ctl_val = UsbRead(HPI_SIE1_MSG_ADR);
       UsbWrite(HPI_SIE1_MSG_ADR, 0);
      
    }

    IOWR(CY7C67200_BASE,HPI_ADDR,0x0506);
    printf("[ENUM PROCESS]:step 8 TD Status Byte is %x\n",IORD(CY7C67200_BASE,HPI_DATA));
    
    IOWR(CY7C67200_BASE,HPI_ADDR,0x0508);
    usb_ctl_val = IORD(CY7C67200_BASE,HPI_DATA);
    printf("[ENUM PROCESS]:step 8 TD Control Byte is %x\n",usb_ctl_val);
    while (usb_ctl_val != 0x03) 
    {
       IORD(CY7C67200_BASE,HPI_STATUS);
       if(UsbRead(HPI_SIE1_MSG_ADR) == 0x1000)
       {
           UsbWrite(HPI_SIE1_MSG_ADR, 0);
           
        
           while (!(IORD(CY7C67200_BASE,HPI_STATUS) & HPI_STATUS_SIE1msg_FLAG) )  //read sie1 msg register
           {
           }
        }
           //usleep(1000);
           IOWR(CY7C67200_BASE,HPI_ADDR,0x0508);
           usb_ctl_val = IORD(CY7C67200_BASE,HPI_DATA); 
    }    
    
    
    
    printf("------------[ENUM PROCESS]:get descriptor (class 0x21) pass!-------------------\n");
    
    //-------------------------------get descriptor (class 0x22)-------------------------------------------//
    //the starting address
    IOWR(CY7C67200_BASE,HPI_ADDR,0x0500); //the start address       
    IOWR(CY7C67200_BASE,HPI_DATA,0x050C); 
    IOWR(CY7C67200_BASE,HPI_DATA,0x0008); //4 port number
    IOWR(CY7C67200_BASE,HPI_DATA,0x02D0); //device address
    IOWR(CY7C67200_BASE,HPI_DATA,0x0001);
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);
    IOWR(CY7C67200_BASE,HPI_DATA,0x0514);
    
    //td content 4 bytes
    IOWR(CY7C67200_BASE,HPI_DATA,0x0681);//c
    IOWR(CY7C67200_BASE,HPI_DATA,0x2200);//e //config 
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000);//0
    IOWR(CY7C67200_BASE,HPI_DATA,0x007B);//2
    
    //data phase IN-1
    IOWR(CY7C67200_BASE,HPI_DATA,0x0580); //514
    IOWR(CY7C67200_BASE,HPI_DATA,0x0008);//6
    IOWR(CY7C67200_BASE,HPI_DATA,0x0290);//8
    IOWR(CY7C67200_BASE,HPI_DATA,0x0041);//a
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);//c
    IOWR(CY7C67200_BASE,HPI_DATA,0x0520);//e
    
    //data phase IN-2
    IOWR(CY7C67200_BASE,HPI_DATA,0x0588); //520
    IOWR(CY7C67200_BASE,HPI_DATA,0x0008);//2
    IOWR(CY7C67200_BASE,HPI_DATA,0x0290);//4
    IOWR(CY7C67200_BASE,HPI_DATA,0x0001);//6 //data0
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);//8
    IOWR(CY7C67200_BASE,HPI_DATA,0x052c);//a
    
    //data phase IN-3
    IOWR(CY7C67200_BASE,HPI_DATA,0x0590); //52c
    IOWR(CY7C67200_BASE,HPI_DATA,0x0008);//e
    IOWR(CY7C67200_BASE,HPI_DATA,0x0290);//530
    IOWR(CY7C67200_BASE,HPI_DATA,0x0041);//2
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);//4
    IOWR(CY7C67200_BASE,HPI_DATA,0x0538);//6
    
    //data phase IN-4
    IOWR(CY7C67200_BASE,HPI_DATA,0x0598); //538
    IOWR(CY7C67200_BASE,HPI_DATA,0x0008);//a
    IOWR(CY7C67200_BASE,HPI_DATA,0x0290);//c
    IOWR(CY7C67200_BASE,HPI_DATA,0x0001);//e //data0
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);//540
    IOWR(CY7C67200_BASE,HPI_DATA,0x0544);//2
    
    //data phase IN-5
    IOWR(CY7C67200_BASE,HPI_DATA,0x05a0); //544
    IOWR(CY7C67200_BASE,HPI_DATA,0x0008);//6
    IOWR(CY7C67200_BASE,HPI_DATA,0x0290);//8
    IOWR(CY7C67200_BASE,HPI_DATA,0x0041);//a //data1
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);//c
    IOWR(CY7C67200_BASE,HPI_DATA,0x0550);//e
    
    //data phase IN-6
    IOWR(CY7C67200_BASE,HPI_DATA,0x05a8); //550
    IOWR(CY7C67200_BASE,HPI_DATA,0x0008);//2
    IOWR(CY7C67200_BASE,HPI_DATA,0x0290);//4
    IOWR(CY7C67200_BASE,HPI_DATA,0x0001);//6 //data0
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);//8
    IOWR(CY7C67200_BASE,HPI_DATA,0x055c);//a
    
    //data phase IN-7
    IOWR(CY7C67200_BASE,HPI_DATA,0x05b0); //c
    IOWR(CY7C67200_BASE,HPI_DATA,0x0008);//e
    IOWR(CY7C67200_BASE,HPI_DATA,0x0290);//560
    IOWR(CY7C67200_BASE,HPI_DATA,0x0041);//2 //data1
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);//4
    IOWR(CY7C67200_BASE,HPI_DATA,0x0568);//6
    
    //data phase IN-8
    IOWR(CY7C67200_BASE,HPI_DATA,0x05b8); //8
    IOWR(CY7C67200_BASE,HPI_DATA,0x0003);//a
    IOWR(CY7C67200_BASE,HPI_DATA,0x0290);//c
    IOWR(CY7C67200_BASE,HPI_DATA,0x0001);//e //data0
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);//570
    IOWR(CY7C67200_BASE,HPI_DATA,0x0574);//2
    
    //status phase
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000); //574
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000);//6
    IOWR(CY7C67200_BASE,HPI_DATA,0x0210);//8
    IOWR(CY7C67200_BASE,HPI_DATA,0x0041);//a
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);//c
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000);//e
     
    UsbWrite(HUSB_SIE1_pCurrentTDPtr,0x0500); //HUSB_SIE1_pCurrentTDPtr
    
   //usleep(100*1000);
   //if no message
    while (!(IORD(CY7C67200_BASE,HPI_STATUS) & HPI_STATUS_SIE1msg_FLAG) )  //read sie1 msg register
    {
    //the starting address
    IOWR(CY7C67200_BASE,HPI_ADDR,0x0500); //the start address       
    IOWR(CY7C67200_BASE,HPI_DATA,0x050C); 
    IOWR(CY7C67200_BASE,HPI_DATA,0x0008); //4 port number
    IOWR(CY7C67200_BASE,HPI_DATA,0x02D0); //device address
    IOWR(CY7C67200_BASE,HPI_DATA,0x0001);
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);
    IOWR(CY7C67200_BASE,HPI_DATA,0x0514);
    
    //td content 4 bytes
    IOWR(CY7C67200_BASE,HPI_DATA,0x0681);//c
    IOWR(CY7C67200_BASE,HPI_DATA,0x2200);//e //config 
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000);//0
    IOWR(CY7C67200_BASE,HPI_DATA,0x007B);//2
    
    //data phase IN-1
    IOWR(CY7C67200_BASE,HPI_DATA,0x0580); //514
    IOWR(CY7C67200_BASE,HPI_DATA,0x0008);//6
    IOWR(CY7C67200_BASE,HPI_DATA,0x0290);//8
    IOWR(CY7C67200_BASE,HPI_DATA,0x0041);//a
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);//c
    IOWR(CY7C67200_BASE,HPI_DATA,0x0520);//e
    
    //data phase IN-2
    IOWR(CY7C67200_BASE,HPI_DATA,0x0588); //520
    IOWR(CY7C67200_BASE,HPI_DATA,0x0008);//2
    IOWR(CY7C67200_BASE,HPI_DATA,0x0290);//4
    IOWR(CY7C67200_BASE,HPI_DATA,0x0001);//6 //data0
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);//8
    IOWR(CY7C67200_BASE,HPI_DATA,0x052c);//a
    
    //data phase IN-3
    IOWR(CY7C67200_BASE,HPI_DATA,0x0590); //52c
    IOWR(CY7C67200_BASE,HPI_DATA,0x0008);//e
    IOWR(CY7C67200_BASE,HPI_DATA,0x0290);//530
    IOWR(CY7C67200_BASE,HPI_DATA,0x0041);//2
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);//4
    IOWR(CY7C67200_BASE,HPI_DATA,0x0538);//6
    
    //data phase IN-4
    IOWR(CY7C67200_BASE,HPI_DATA,0x0598); //538
    IOWR(CY7C67200_BASE,HPI_DATA,0x0008);//a
    IOWR(CY7C67200_BASE,HPI_DATA,0x0290);//c
    IOWR(CY7C67200_BASE,HPI_DATA,0x0001);//e //data0
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);//540
    IOWR(CY7C67200_BASE,HPI_DATA,0x0544);//2
    
    //data phase IN-5
    IOWR(CY7C67200_BASE,HPI_DATA,0x05a0); //544
    IOWR(CY7C67200_BASE,HPI_DATA,0x0008);//6
    IOWR(CY7C67200_BASE,HPI_DATA,0x0290);//8
    IOWR(CY7C67200_BASE,HPI_DATA,0x0041);//a //data1
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);//c
    IOWR(CY7C67200_BASE,HPI_DATA,0x0550);//e
    
    //data phase IN-6
    IOWR(CY7C67200_BASE,HPI_DATA,0x05a8); //550
    IOWR(CY7C67200_BASE,HPI_DATA,0x0008);//2
    IOWR(CY7C67200_BASE,HPI_DATA,0x0290);//4
    IOWR(CY7C67200_BASE,HPI_DATA,0x0001);//6 //data0
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);//8
    IOWR(CY7C67200_BASE,HPI_DATA,0x055c);//a
    
    //data phase IN-7
    IOWR(CY7C67200_BASE,HPI_DATA,0x05b0); //c
    IOWR(CY7C67200_BASE,HPI_DATA,0x0008);//e
    IOWR(CY7C67200_BASE,HPI_DATA,0x0290);//560
    IOWR(CY7C67200_BASE,HPI_DATA,0x0041);//2 //data1
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);//4
    IOWR(CY7C67200_BASE,HPI_DATA,0x0568);//6
    
    //data phase IN-8
    IOWR(CY7C67200_BASE,HPI_DATA,0x05b8); //8
    IOWR(CY7C67200_BASE,HPI_DATA,0x0003);//a
    IOWR(CY7C67200_BASE,HPI_DATA,0x0290);//c
    IOWR(CY7C67200_BASE,HPI_DATA,0x0001);//e //data1
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);//570
    IOWR(CY7C67200_BASE,HPI_DATA,0x0574);//2
    
    //status phase
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000); //574
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000);//6
    IOWR(CY7C67200_BASE,HPI_DATA,0x0210);//8
    IOWR(CY7C67200_BASE,HPI_DATA,0x0041);//a
    IOWR(CY7C67200_BASE,HPI_DATA,0x0013);//c
    IOWR(CY7C67200_BASE,HPI_DATA,0x0000);//e
          
    UsbWrite(HUSB_SIE1_pCurrentTDPtr,0x0500); //HUSB_SIE1_pCurrentTDPtr
    usleep(10*1000);
    }
    
    usb_ctl_val = UsbRead(HPI_SIE1_MSG_ADR);
    UsbWrite(HPI_SIE1_MSG_ADR, 0);
    while (usb_ctl_val != 0x1000)  //read sie1 msg register
    {
       if(usb_ctl_val == 0x000)
       {
       }
       else
       {
        printf("[SIE1 MSG]: SIE 1 msg reg is %x\n",usb_ctl_val);
       }
       usb_ctl_val = UsbRead(HPI_SIE1_MSG_ADR);
       UsbWrite(HPI_SIE1_MSG_ADR, 0);
      
    }

    IOWR(CY7C67200_BASE,HPI_ADDR,0x0506);
    printf("[ENUM PROCESS]: step 9 TD Status Byte is %x\n",IORD(CY7C67200_BASE,HPI_DATA));
    
    IOWR(CY7C67200_BASE,HPI_ADDR,0x0508);
    usb_ctl_val = IORD(CY7C67200_BASE,HPI_DATA);
    printf("[ENUM PROCESS]: step 9 TD Control Byte is %x\n",usb_ctl_val);
    while (usb_ctl_val != 0x03) 
    {
       IORD(CY7C67200_BASE,HPI_STATUS);
       if(UsbRead(HPI_SIE1_MSG_ADR) == 0x1000)
       {
           UsbWrite(HPI_SIE1_MSG_ADR, 0);
                   
           while (!(IORD(CY7C67200_BASE,HPI_STATUS) & HPI_STATUS_SIE1msg_FLAG) )  //read sie1 msg register
           {
            
           }
        }
           //usleep(1000);
           IOWR(CY7C67200_BASE,HPI_ADDR,0x0508);
           usb_ctl_val = IORD(CY7C67200_BASE,HPI_DATA); 
    }    
       
    printf("---------------[ENUM PROCESS]:get descriptor (class 0x22) pass!----------------\n");
    

    
    //-----------------------------------get mouse x y button value------------------------------------------------//
    usleep(10000);
    while(1)
    {
      BullpenHostPollInput();
      toggle++;
      IOWR(CY7C67200_BASE,HPI_ADDR,0x0500); //the start address       
      //data phase IN-1
      IOWR(CY7C67200_BASE,HPI_DATA,0x051c); //500
      if(data_size ==8)
      {
          IOWR(CY7C67200_BASE,HPI_DATA,0x0006);//2 data length
      }
      else
      {
          IOWR(CY7C67200_BASE,HPI_DATA,0x000f & data_size);//2 data length
      }
      IOWR(CY7C67200_BASE,HPI_DATA,0x0291);//4 //endpoint 1
      if(toggle%2)
      {
          IOWR(CY7C67200_BASE,HPI_DATA,0x0001);//6 //data 1
      }
      else
      {
          IOWR(CY7C67200_BASE,HPI_DATA,0x0041);//6 //data 1
      }
      IOWR(CY7C67200_BASE,HPI_DATA,0x0013);//8
      IOWR(CY7C67200_BASE,HPI_DATA,0x0000);//a
      UsbWrite(HUSB_SIE1_pCurrentTDPtr,0x0500); //HUSB_SIE1_pCurrentTDPtr
      //usleep(10*1000);    
      while (!(IORD(CY7C67200_BASE,HPI_STATUS) & HPI_STATUS_SIE1msg_FLAG) )  //read sie1 msg register
      {
          IOWR(CY7C67200_BASE,HPI_ADDR,0x0500); //the start address       
          //data phase IN-1
          IOWR(CY7C67200_BASE,HPI_DATA,0x051c); //500
          if(data_size ==8)
          {
             IOWR(CY7C67200_BASE,HPI_DATA,0x0006);//2 data length
          }
          else
          {
             IOWR(CY7C67200_BASE,HPI_DATA,0x000f & data_size);//2 data length
          }
          IOWR(CY7C67200_BASE,HPI_DATA,0x0291);//4 //endpoint 1
          if(toggle%2)
          {
            IOWR(CY7C67200_BASE,HPI_DATA,0x0001);//6 //data 1
          }
          else
          {
            IOWR(CY7C67200_BASE,HPI_DATA,0x0041);//6 //data 1
          }
          IOWR(CY7C67200_BASE,HPI_DATA,0x0013);//8
          IOWR(CY7C67200_BASE,HPI_DATA,0x0000);//a
          UsbWrite(HUSB_SIE1_pCurrentTDPtr,0x0500); //HUSB_SIE1_pCurrentTDPtr
          usleep(10*1000);
      }//end while
      usb_ctl_val = UsbRead(HPI_SIE1_MSG_ADR);
      UsbWrite(HPI_SIE1_MSG_ADR, 0);
      while (usb_ctl_val != 0x1000)  //read sie1 msg register
      {
         if(usb_ctl_val == 0x000)
         {}
         else
         {
            printf("[SIE1 MSG]:SIE1 msg reg is %x\n",usb_ctl_val);
         }
         usb_ctl_val = UsbRead(HPI_SIE1_MSG_ADR);
         UsbWrite(HPI_SIE1_MSG_ADR, 0);
      }
      IOWR(CY7C67200_BASE,HPI_ADDR,0x0508);
      usb_ctl_val = IORD(CY7C67200_BASE,HPI_DATA);

      if (usb_ctl_val != 0x03) 
      {
         pbutton = 0;
         dx = 0;
         dy = 0;
         button_value = 0;
      }
    
      else
     {
        if(data_size != 8 )  
        {
          IOWR(CY7C67200_BASE,HPI_ADDR,0x051c); //the start address  
          button_value = IORD(CY7C67200_BASE,HPI_DATA);
          if((button_value & 0x00ff) ==0x0001)
          {
           //printf("left button\n");
            pbutton = 1;
          }
          else
          if((button_value& 0x00ff) ==0x0002)
          {
           //printf("right button\n");
           pbutton = 2;    
          }
          else
          {
           pbutton = 0;
          }
          if((signed char)((button_value>>8)&0x00ff) != 0)
          {
       
             if((signed char)((button_value>>8)&0x00ff )==dx)
             {
                dx = 0;
             }
              else
             {
                dx = (signed char)((button_value>>8)&0x00ff);
             }
       
          }
       
       button_value = IORD(CY7C67200_BASE,HPI_DATA);
    
       if(button_value&0xff)
       {
          //printf("dy value is %d\n",button_value&0xff);
          if((signed char)(button_value&0x00ff) == dy)
          {
             dy = 0;
          }
          else
          {
             dy = (signed char)(button_value&0xff);
          }
        
        }
      }
      else //>8
      {
        IOWR(CY7C67200_BASE,HPI_ADDR,0x051c); //the start address  
        button_value = IORD(CY7C67200_BASE,HPI_DATA);
         if(((button_value>>8) & 0x00ff) ==0x0001)
        {
           //printf("left button\n");
           pbutton = 1;
        }
        else
        if(((button_value>>8) & 0x00ff) ==0x0002)
        {
           //printf("right button\n");
           pbutton = 2;    
        }
        else
        {
           pbutton = 0;
        }
        button_value = IORD(CY7C67200_BASE,HPI_DATA);
        if((signed char)((button_value>>8)&0x00ff) != 0)
        {
           if((signed char)((button_value>>8)&0x00ff )==dy)
           {
              dy = 0;
           }
           else
           {
              dy = (signed char)((button_value>>8)&0x00ff);
           }
       
        }
       
       if(button_value&0x0ff)
       {
          //printf("dy value is %d\n",button_value&0xff);
          if((signed char)(button_value&0x00ff) == dx)
          {
             dx = 0;
          }
          else
          {
             dx = (signed char)(button_value&0xff);
          }
        
        }
      }
        
    }    
     
    px = px + dx;
    py = py + dy;
    
    px=maxmin(px,639,0);
    py=maxmin(py,479,0);
    
    SEG7_Hex((px<<16)+py,0);
    IOWR(LEDR_BASE,0,px |
         ((pbutton == 1) ? BULLPEN_MOUSE_LEFT : 0) |
         ((pbutton == 2) ? BULLPEN_MOUSE_RIGHT : 0));
    IOWR(LEDG_BASE,0,py);

    if (pbutton == 1 && last_pbutton != 1 && BullpenMouseInNextButton(px, py)) {
       printf("\n[BULLPEN HOST] NEXT requested. Capture and send a fresh BMAP now.\n");
    }
    last_pbutton = pbutton;

    Set_Cursor_XY(px,py);
    if(pbutton==1)
    Vga_Set_Pixel(VPG_BASE,px,py);
    else if(pbutton==2)
    Vga_Clr_Pixel(VPG_BASE,px,py);
    
    if (px != last_print_px || py != last_print_py || pbutton != last_print_button) {
       printf("\n[MOUSE XY]:%d, %d", px, py);
       last_print_px = px;
       last_print_py = py;
       last_print_button = pbutton;
    }
    usleep(5*1000);
    //USB hot plug routine
    usb_ctl_val = UsbRead(ctl_reg);
    usleep(5*1000);
    usb_ctl_val = UsbRead(ctl_reg);
    usleep(5*1000);
    usb_ctl_val = UsbRead(ctl_reg);
    usleep(5*1000);
    usb_ctl_val = UsbRead(ctl_reg);
    usleep(5*1000);
    usb_ctl_val = UsbRead(ctl_reg);
    usleep(5*1000);
    usb_ctl_val = UsbRead(ctl_reg);
    usleep(5*1000);

    if(!(usb_ctl_val & no_device))
    {
       printf("\n[INFO]: the mouse has been removed!!! \n");
       printf("[INFO]: please insert again!!! \n");
    };
    usleep(5000);
    usb_ctl_val = UsbRead(ctl_reg);
    while (!(usb_ctl_val & no_device))
    {
       
       usb_ctl_val = UsbRead(ctl_reg);
       usleep(5*1000);
       usb_ctl_val = UsbRead(ctl_reg);
       usleep(5*1000);
       usb_ctl_val = UsbRead(ctl_reg);
       usleep(5*1000);

       if(usb_ctl_val & no_device)
         goto USB_HOT_PLUG;
       
       usleep(200);

    }
    
    }//end while
    
    return 0;
}

//-------------USB operation sub function-----------
/*****************************************************************************/
/**
*
* This function writes data to the internal registers of the Cypress
* CY7C67200 USB controller.
*
* @param    Address is the address of the register.
* @param    Data is the data to be written to the register.
*
* @return   None
*
* @note     None
*
******************************************************************************/
void UsbWrite(alt_u16 Address, alt_u16 Data)
{
    //XIo_Out16(USB_ADDRESS, Address);
    IOWR(CY7C67200_BASE,HPI_ADDR,Address);
    //usleep(10);
    
    //XIo_Out16(USB_DATA, Data);
    IOWR(CY7C67200_BASE,HPI_DATA,Data); 
}

/*****************************************************************************/
/**
*
* This function reads data from the internal registers of the Cypress
* CY7C67200 USB controller.
*
* @param    Address is the address of the register.
*
* @return   The data read from the specified address
*
* @note     None
*
******************************************************************************/
alt_u16 UsbRead(alt_u16 Address)
{
    //XIo_Out16(HPI_ADDR, Address);
    IOWR(CY7C67200_BASE,HPI_ADDR,Address);
    //usleep(20);
    return IORD(CY7C67200_BASE,HPI_DATA);
}


/*****************************************************************************/
/**
*
* This function does a software reset of the Cypress CY7C67200 USB controller.
*
* @param    UsbBaseAddress is the starting location of the USB internal memory
*           to which this bin file data is written.
*
* @return   None
*
* @note     None
*
******************************************************************************/
void UsbSoftReset()
{
    //XIo_Out16(USB_MAILBOX, COMM_RESET);
    IOWR(CY7C67200_BASE,HPI_MAILBOX,COMM_RESET); //COMM_JUMP2CODE
    usleep(100000);
    printf("[USB INIT]:reset finished!\n");

    usleep(500000);
    printf("[USB INIT]:Clear up the interrupt\r\n");
    IORD(CY7C67200_BASE,HPI_MAILBOX);
    IORD(CY7C67200_BASE,HPI_STATUS);

    // Had to add the write due to a bug in BIOS where they overwrite
    // the mailbox after initialization with garbage.  The read clears
    // any pending interrupts.
    UsbRead (HPI_SIE1_MSG_ADR);
    UsbWrite (HPI_SIE1_MSG_ADR, 0);
    UsbRead (HPI_SIE2_MSG_ADR);
    UsbWrite (HPI_SIE2_MSG_ADR, 0);

    UsbWrite (HOST1_STAT_REG, 0xFFFF);
    UsbWrite (HOST2_STAT_REG, 0xFFFF);
}
