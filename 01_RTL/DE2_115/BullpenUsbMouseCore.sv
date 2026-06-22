module BullpenUsbMouseCore (
    input  logic        i_clk,
    input  logic        i_rst_n,
    input  logic        i_solve_key_n,
    input  logic [9:0]  i_vga_x,
    input  logic [9:0]  i_vga_y,
    input  logic        i_vga_visible,
    input  logic [9:0]  i_mouse_x,
    input  logic [8:0]  i_mouse_y,
    input  logic        i_mouse_left,
    input  logic        i_mouse_right,
    input  logic [17:0] i_host_ledr,
    input  logic [8:0]  i_host_ledg,
    input  logic        i_host_mode,
    input  logic        i_use_host_map,
    input  logic        i_mus_mode,
    input  logic        i_motor_solution_request,
    output logic [7:0]  o_vga_r,
    output logic [7:0]  o_vga_g,
    output logic [7:0]  o_vga_b,
    output logic [17:0] o_ledr,
    output logic [8:0]  o_ledg,
    output logic [99:0] o_solution_board,
    output logic        o_solution_valid,
    output logic [139:0] o_route_cells,
    output logic [4:0]   o_route_len,
    output logic         o_route_ready
);

localparam BOARD_X0 = 10'd120;
localparam BOARD_Y0 = 10'd40;
localparam CELL     = 10'd40;
localparam BOARD_SZ = 10'd400;
localparam NEXT_X0  = 10'd16;
localparam NEXT_Y0  = 10'd40;
localparam NEXT_W   = 10'd88;
localparam NEXT_H   = 10'd44;
localparam RULE_ALL = 31'h7fffffff;
localparam MUS_SOLVER_LANES = 16;
localparam DEFAULT_AREA_MAP =
    400'h0000013333000011333300001114445800061444588866444458886664445828886994552228999752222999775552999977;

logic [399:0] host_area_map;
logic [399:0] display_area_map;
logic [99:0]  player_board;
logic [99:0]  no_mark_board;
logic [99:0]  solution_board;
logic [99:0]  display_board;
logic [99:0]  display_no_mark_board;
logic [139:0] route_cells;
logic [4:0]   route_len;
logic         route_ready;
logic         solver_start;
logic         solver_busy;
logic         solver_done;
logic         solver_done_seen;
logic         solver_unsat;
logic         solver_timeout;
logic         mouse_left_d;
logic         mouse_right_d;
logic         host_toggle_d;
logic         host_map_loaded;
logic         host_rx_seen;
logic         host_solve_seen;
logic         local_solve_pending;
logic [2:0]   solve_key_sync;
logic [1:0]   mus_switch_sync;
logic         mus_start;
logic         mus_active;
logic         mus_result_valid;
logic [99:0]  mus_player_snapshot;
logic [399:0] mus_area_snapshot;
logic [MUS_SOLVER_LANES-1:0]      mus_solver_start;
logic [MUS_SOLVER_LANES*31-1:0]   mus_solver_masks;
logic [MUS_SOLVER_LANES-1:0]      mus_solver_done;
logic [MUS_SOLVER_LANES-1:0]      mus_solver_unsat;
logic [MUS_SOLVER_LANES-1:0]      mus_solver_timeout;
logic [MUS_SOLVER_LANES*100-1:0]  mus_solver_solutions;
logic [30:0]  mus_final;
logic [30:0]  mus_result;
logic         mus_done;
logic         mus_too_large;
logic         mus_timeout;
logic         mus_result_too_large;
logic         mus_lock;
logic         mus_engine_rst_n;

logic        mouse_in_board;
logic        mouse_in_next_button;
logic [9:0]  mouse_bx;
logic [9:0]  mouse_by;
logic [3:0]  mouse_cell_x;
logic [3:0]  mouse_cell_y;
logic [6:0]  mouse_cell_idx;
logic        cursor_pixel;
logic [7:0]  render_r;
logic [7:0]  render_g;
logic [7:0]  render_b;
logic        host_valid;
logic        host_toggle;
logic        host_solve;
logic        host_route;
logic        host_route_ready;
logic [6:0]  host_cell_idx;
logic [4:0]  host_route_idx;
logic [6:0]  host_route_cell;
logic [3:0]  host_area_id;
logic        host_player;
logic        host_strobe;
logic        next_click;
genvar      mus_lane;

MaskedBullpenSolver solver (
    .clk(i_clk),
    .rst_n(i_rst_n),
    .start(solver_start),
    .rule_mask(RULE_ALL),
    .area_map_in(display_area_map),
    .player_cows(player_board),
    .unsat_flag(solver_unsat),
    .timeout_flag(solver_timeout),
    .solution_board(solution_board),
    .done(solver_done)
);

MusExtractor #(
    .MAX_SIZE_MUS(7),
    .SOLVER_LANES(MUS_SOLVER_LANES)
) mus_extractor (
    .clk(i_clk),
    .rst_n(mus_engine_rst_n),
    .start_mus(mus_start),
    .player_board(mus_player_snapshot),
    .area_map(mus_area_snapshot),
    .solver_start(mus_solver_start),
    .solver_masks(mus_solver_masks),
    .solver_done(mus_solver_done),
    .solver_is_unsat(mus_solver_unsat),
    .solver_timed_out(mus_solver_timeout),
    .solver_solutions(mus_solver_solutions),
    .final_mus(mus_final),
    .mus_done(mus_done),
    .mus_too_large(mus_too_large),
    .mus_timeout(mus_timeout)
);

generate
    for (mus_lane = 0; mus_lane < MUS_SOLVER_LANES; mus_lane = mus_lane + 1) begin : gen_mus_solvers
        MaskedBullpenSolver mus_solver (
            .clk(i_clk),
            .rst_n(mus_engine_rst_n),
            .start(mus_solver_start[mus_lane]),
            .rule_mask(mus_solver_masks[mus_lane*31 +: 31]),
            .area_map_in(mus_area_snapshot),
            .player_cows(mus_player_snapshot),
            .unsat_flag(mus_solver_unsat[mus_lane]),
            .timeout_flag(mus_solver_timeout[mus_lane]),
            .solution_board(mus_solver_solutions[mus_lane*100 +: 100]),
            .done(mus_solver_done[mus_lane])
        );
    end
endgenerate

assign mouse_in_board = (i_mouse_x >= BOARD_X0) && (i_mouse_x < BOARD_X0 + BOARD_SZ) &&
                        ({1'b0, i_mouse_y} >= BOARD_Y0) && ({1'b0, i_mouse_y} < BOARD_Y0 + BOARD_SZ);
assign mouse_in_next_button = (i_mouse_x >= NEXT_X0) && (i_mouse_x < NEXT_X0 + NEXT_W) &&
                              ({1'b0, i_mouse_y} >= NEXT_Y0) && ({1'b0, i_mouse_y} < NEXT_Y0 + NEXT_H);
assign mouse_bx = i_mouse_x - BOARD_X0;
assign mouse_by = {1'b0, i_mouse_y} - BOARD_Y0;
assign mouse_cell_x = mouse_bx / CELL;
assign mouse_cell_y = mouse_by / CELL;
assign mouse_cell_idx = mouse_cell_y * 7'd10 + mouse_cell_x;
assign display_board = solver_done_seen && !solver_unsat && !solver_timeout ? solution_board : player_board;
assign display_no_mark_board = solver_done_seen ? 100'd0 : no_mark_board;
assign display_area_map = i_use_host_map ? host_area_map : DEFAULT_AREA_MAP;
assign o_solution_board = solution_board;
assign o_solution_valid = solver_done_seen && !solver_unsat && !solver_timeout;
assign o_route_cells = route_cells;
assign o_route_len = route_len;
assign o_route_ready = route_ready;
assign mus_lock = mus_active || mus_switch_sync[1];
assign mus_engine_rst_n = i_rst_n && (mus_switch_sync[0] || mus_switch_sync[1]);
assign host_valid = i_host_ledr[17];
assign host_toggle = i_host_ledr[16];
assign host_solve = i_host_ledr[15];
assign host_route = i_host_ledr[14];
assign host_route_ready = i_host_ledr[13];
assign host_cell_idx = i_host_ledg[6:0];
assign host_route_idx = i_host_ledg[4:0];
assign host_route_cell = i_host_ledr[6:0];
assign host_area_id = i_host_ledr[3:0];
assign host_player = i_host_ledr[4];
assign host_strobe = host_valid && (host_toggle != host_toggle_d);
assign next_click = !i_host_mode && !host_valid && !mus_lock &&
                    i_mouse_left && !mouse_left_d && mouse_in_next_button;

always_ff @(posedge i_clk or negedge i_rst_n) begin
    if (!i_rst_n) begin
        host_area_map    <= DEFAULT_AREA_MAP;
        player_board     <= 100'd0;
        no_mark_board    <= 100'd0;
        solver_start     <= 1'b0;
        solver_busy      <= 1'b0;
        solver_done_seen <= 1'b0;
        mouse_left_d     <= 1'b0;
        mouse_right_d    <= 1'b0;
        host_toggle_d    <= 1'b0;
        host_map_loaded  <= 1'b0;
        host_rx_seen     <= 1'b0;
        host_solve_seen  <= 1'b0;
        local_solve_pending <= 1'b0;
        route_cells      <= 140'd0;
        route_len        <= 5'd0;
        route_ready      <= 1'b0;
        solve_key_sync   <= 3'b111;
        mus_switch_sync  <= 2'b00;
        mus_start        <= 1'b0;
        mus_active       <= 1'b0;
        mus_result_valid <= 1'b0;
        mus_player_snapshot <= 100'd0;
        mus_area_snapshot <= DEFAULT_AREA_MAP;
        mus_result       <= 31'd0;
        mus_result_too_large <= 1'b0;
    end else begin
        solver_start   <= 1'b0;
        mus_start      <= 1'b0;
        mouse_left_d   <= i_mouse_left;
        mouse_right_d  <= i_mouse_right;
        solve_key_sync <= {solve_key_sync[1:0], i_solve_key_n};
        mus_switch_sync <= {mus_switch_sync[0], i_mus_mode};

        if (mus_switch_sync == 2'b01 && !mus_active && !solver_busy) begin
            mus_player_snapshot <= player_board;
            mus_area_snapshot   <= display_area_map;
            mus_result          <= 31'd0;
            mus_result_valid    <= 1'b0;
            mus_result_too_large <= 1'b0;
            mus_active          <= 1'b1;
            mus_start           <= 1'b1;
        end else if (mus_done && mus_active) begin
            mus_result       <= mus_final;
            mus_result_valid <= 1'b1;
            mus_result_too_large <= mus_too_large || mus_timeout;
            mus_active       <= 1'b0;
        end

        if (mus_switch_sync == 2'b10) begin
            mus_start <= 1'b0;
            mus_active <= 1'b0;
            mus_result_valid <= 1'b0;
            mus_result_too_large <= 1'b0;
            mus_result <= 31'd0;
        end

        if (host_strobe && !solver_busy && !mus_lock) begin
            host_toggle_d <= host_toggle;
            solver_done_seen <= 1'b0;
            host_rx_seen <= 1'b1;

            if (host_route) begin
                if (host_route_ready) begin
                    route_len <= host_route_idx;
                    route_ready <= 1'b1;
                end else if (host_route_idx < 5'd20) begin
                    route_cells[host_route_idx * 7 +: 7] <= host_route_cell;
                    route_ready <= 1'b0;
                end
            end else if (host_solve) begin
                solver_start <= 1'b1;
                solver_busy <= 1'b1;
                host_solve_seen <= 1'b1;
                local_solve_pending <= 1'b0;
            end else if (host_cell_idx < 7'd100) begin
                if (host_cell_idx == 7'd0) begin
                    host_map_loaded <= 1'b0;
                    host_solve_seen <= 1'b0;
                    route_len <= 5'd0;
                    route_ready <= 1'b0;
                end
                host_area_map[host_cell_idx * 4 +: 4] <= host_area_id;
                player_board[host_cell_idx] <= host_player;
                no_mark_board[host_cell_idx] <= 1'b0;
                if (host_cell_idx == 7'd99) begin
                    host_map_loaded <= 1'b1;
                end
            end
        end else if (next_click && !solver_busy) begin
            player_board <= 100'd0;
            no_mark_board <= 100'd0;
            solver_done_seen <= 1'b0;
            local_solve_pending <= 1'b0;
        end else if (!i_host_mode && !host_valid && !mus_lock && i_mouse_left && !mouse_left_d && mouse_in_board && !solver_done_seen && !solver_busy) begin
            player_board[mouse_cell_idx] <= ~player_board[mouse_cell_idx];
            no_mark_board[mouse_cell_idx] <= 1'b0;
        end else if (!i_host_mode && !host_valid && !mus_lock && i_mouse_right && !mouse_right_d && mouse_in_board && !solver_done_seen && !solver_busy) begin
            no_mark_board[mouse_cell_idx] <= ~no_mark_board[mouse_cell_idx];
            player_board[mouse_cell_idx] <= 1'b0;
        end

        if (i_motor_solution_request && !solver_busy && !mus_lock) begin
            player_board     <= 100'd0;
            no_mark_board    <= 100'd0;
            solver_done_seen <= 1'b0;
            local_solve_pending <= 1'b1;
        end else if (local_solve_pending && !solver_busy) begin
            solver_start     <= 1'b1;
            solver_busy      <= 1'b1;
            local_solve_pending <= 1'b0;
        end else if (!i_host_mode && !host_valid && !mus_lock && solve_key_sync[2:1] == 2'b10 && !solver_busy) begin
            player_board     <= 100'd0;
            no_mark_board    <= 100'd0;
            solver_done_seen <= 1'b0;
            // KEY2 toggles the solved view. When the answer is already
            // visible, return to a blank player board without solving again.
            local_solve_pending <= !solver_done_seen;
        end else if (solver_done) begin
            solver_busy      <= 1'b0;
            solver_done_seen <= 1'b1;
        end
    end
end

BullpenVgaRenderer renderer (
    .i_x(i_vga_x),
    .i_y(i_vga_y),
    .i_visible(i_vga_visible),
    .i_show_map(1'b1),
    .i_show_solution(1'b1),
    .i_solver_busy(solver_busy),
    .i_solver_done(solver_done_seen),
    .i_solver_unsat(solver_unsat || solver_timeout),
    .i_mus_show(mus_switch_sync[1]),
    .i_mus_busy(mus_active),
    .i_mus_done(mus_result_valid),
    .i_mus_too_large(mus_result_too_large),
    .i_mus_mask(mus_result),
    .i_next_pressed(mouse_in_next_button && i_mouse_left),
    .i_area_map(display_area_map),
    .i_solution_board(display_board),
    .i_no_mark_board(display_no_mark_board),
    .o_r(render_r),
    .o_g(render_g),
    .o_b(render_b)
);

assign cursor_pixel = i_vga_visible &&
                      (((i_vga_y == {1'b0, i_mouse_y}) &&
                        (i_vga_x >= i_mouse_x) && (i_vga_x < i_mouse_x + 10'd16)) ||
                       ((i_vga_x == i_mouse_x) &&
                        (i_vga_y >= {1'b0, i_mouse_y}) && (i_vga_y < {1'b0, i_mouse_y} + 10'd16)) ||
                       ((i_vga_x >= i_mouse_x) && (i_vga_x < i_mouse_x + 10'd6) &&
                        (i_vga_y >= {1'b0, i_mouse_y}) && (i_vga_y < {1'b0, i_mouse_y} + 10'd6)));

always_comb begin
    o_vga_r = render_r;
    o_vga_g = render_g;
    o_vga_b = render_b;

    if (!i_host_mode && cursor_pixel) begin
        o_vga_r = i_mouse_left ? 8'hff : 8'hff;
        o_vga_g = i_mouse_left ? 8'hd0 : (i_mouse_right ? 8'h80 : 8'hff);
        o_vga_b = i_mouse_left ? 8'h20 : (i_mouse_right ? 8'h80 : 8'hff);
    end
end

assign o_ledr = {solver_done_seen, solver_unsat, host_map_loaded, i_host_mode, i_use_host_map, route_ready, host_solve_seen, i_mouse_left, i_mouse_x};
// Board-visible MUS diagnostics. These LEDs do not participate in the
// Nios-to-FPGA map protocol; they only expose internal state for testing.
// LEDG8: synchronized SW15, LEDG7: calculating, LEDG6: result valid,
// LEDG5: no MUS found within MAX_SIZE_MUS.
assign o_ledg = {mus_switch_sync[1], mus_active, mus_result_valid,
                 mus_result_too_large, solver_busy, host_valid,
                 host_toggle, host_solve, i_mouse_left};

endmodule
