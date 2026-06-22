module BullpenVgaRenderer (
    input  logic [9:0]   i_x,
    input  logic [9:0]   i_y,
    input  logic         i_visible,
    input  logic         i_show_map,
    input  logic         i_show_solution,
    input  logic         i_solver_busy,
    input  logic         i_solver_done,
    input  logic         i_solver_unsat,
    input  logic         i_mus_show,
    input  logic         i_mus_busy,
    input  logic         i_mus_done,
    input  logic         i_mus_too_large,
    input  logic [30:0]  i_mus_mask,
    input  logic         i_next_pressed,
    input  logic [399:0] i_area_map,
    input  logic [99:0]  i_solution_board,
    input  logic [99:0]  i_no_mark_board,
    output logic [7:0]   o_r,
    output logic [7:0]   o_g,
    output logic [7:0]   o_b
);

localparam BOARD_X0 = 10'd120;
localparam BOARD_Y0 = 10'd40;
localparam CELL     = 10'd40;
localparam BOARD_SZ = 10'd400;
localparam NEXT_X0  = 10'd16;
localparam NEXT_Y0  = 10'd40;
localparam NEXT_W   = 10'd88;
localparam NEXT_H   = 10'd44;

logic in_board;
logic [9:0] bx;
logic [9:0] by;
logic [3:0] cell_x;
logic [3:0] cell_y;
logic [6:0] cell_idx;
logic [6:0] safe_cell_idx;
logic [3:0] area_id;
logic [7:0] area_r;
logic [7:0] area_g;
logic [7:0] area_b;
logic grid_line;
logic bull_pixel;
logic no_mark_pixel;
logic next_button_pixel;
logic next_button_border;
logic next_text_pixel;
logic [9:0] next_text_x;
logic [9:0] next_text_y;
logic [9:0] next_lx_e;
logic [9:0] next_lx_x;
logic [9:0] next_lx_t;
logic [9:0] cell_px;
logic [9:0] cell_py;
logic       mus_lamp_pixel;
logic       mus_lamp_inner;
logic       mus_lamp_on;
logic [1:0] mus_lamp_group;
logic [3:0] mus_lamp_area_id;
logic [7:0] mus_group_r;
logic [7:0] mus_group_g;
logic [7:0] mus_group_b;
integer mus_idx;

assign in_board = (i_x >= BOARD_X0) && (i_x < BOARD_X0 + BOARD_SZ) &&
                  (i_y >= BOARD_Y0) && (i_y < BOARD_Y0 + BOARD_SZ);
assign bx = i_x - BOARD_X0;
assign by = i_y - BOARD_Y0;
assign cell_x = bx / CELL;
assign cell_y = by / CELL;
assign cell_idx = cell_y * 7'd10 + cell_x;
assign safe_cell_idx = in_board ? cell_idx : 7'd0;
assign area_id = i_area_map[safe_cell_idx * 4 +: 4];
assign cell_px = bx - (cell_x * CELL);
assign cell_py = by - (cell_y * CELL);
assign grid_line = (cell_px == 10'd0) || (cell_py == 10'd0) ||
                   (cell_px == CELL - 10'd1) || (cell_py == CELL - 10'd1);
assign bull_pixel = in_board && i_show_solution && i_solution_board[safe_cell_idx] &&
                    (cell_px >= 10'd10) && (cell_px <= 10'd29) &&
                    (cell_py >= 10'd10) && (cell_py <= 10'd29);
assign no_mark_pixel = in_board && i_show_solution && i_no_mark_board[safe_cell_idx] &&
                       !i_solution_board[safe_cell_idx] &&
                       (((cell_px >= 10'd11) && (cell_px <= 10'd28) &&
                         (cell_py >= 10'd11) && (cell_py <= 10'd28) &&
                         ((cell_px - cell_py <= 10'd2) || (cell_py - cell_px <= 10'd2))) ||
                        ((cell_px >= 10'd11) && (cell_px <= 10'd28) &&
                         (cell_py >= 10'd11) && (cell_py <= 10'd28) &&
                         (((cell_px + cell_py) >= 10'd37) && ((cell_px + cell_py) <= 10'd41))));
assign next_button_pixel = (i_x >= NEXT_X0) && (i_x < NEXT_X0 + NEXT_W) &&
                           (i_y >= NEXT_Y0) && (i_y < NEXT_Y0 + NEXT_H);
assign next_button_border = next_button_pixel &&
                            ((i_x < NEXT_X0 + 10'd3) || (i_x >= NEXT_X0 + NEXT_W - 10'd3) ||
                             (i_y < NEXT_Y0 + 10'd3) || (i_y >= NEXT_Y0 + NEXT_H - 10'd3));
assign next_text_x = i_x - (NEXT_X0 + 10'd10);
assign next_text_y = i_y - (NEXT_Y0 + 10'd12);
assign next_lx_e = next_text_x - 10'd14;
assign next_lx_x = next_text_x - 10'd28;
assign next_lx_t = next_text_x - 10'd42;

always_comb begin
    next_text_pixel = 1'b0;

    if (next_button_pixel && next_text_y < 10'd20) begin
        // N
        if (next_text_x < 10'd10) begin
            next_text_pixel = (next_text_x < 10'd2) || (next_text_x >= 10'd8) ||
                              ((next_text_x >= (next_text_y >> 1)) &&
                               (next_text_x <= (next_text_y >> 1) + 10'd1));
        end

        // E
        if ((next_text_x >= 10'd14) && (next_text_x < 10'd24)) begin
            next_text_pixel = next_text_pixel ||
                              (next_lx_e < 10'd2) ||
                              (next_text_y < 10'd2) ||
                              ((next_text_y >= 10'd9) && (next_text_y < 10'd11)) ||
                              (next_text_y >= 10'd18);
        end

        // X
        if ((next_text_x >= 10'd28) && (next_text_x < 10'd38)) begin
            next_text_pixel = next_text_pixel ||
                              ((next_lx_x >= (next_text_y >> 1)) &&
                               (next_lx_x <= (next_text_y >> 1) + 10'd1)) ||
                              ((next_lx_x + (next_text_y >> 1) >= 10'd8) &&
                               (next_lx_x + (next_text_y >> 1) <= 10'd10));
        end

        // T
        if ((next_text_x >= 10'd42) && (next_text_x < 10'd52)) begin
            next_text_pixel = next_text_pixel ||
                              (next_text_y < 10'd2) ||
                              ((next_lx_t >= 10'd4) && (next_lx_t < 10'd6));
        end
    end
end

always_comb begin
    mus_lamp_pixel = 1'b0;
    mus_lamp_inner = 1'b0;
    mus_lamp_on = 1'b0;
    mus_lamp_group = 2'd0;
    mus_lamp_area_id = 4'd0;

    for (mus_idx = 0; mus_idx < 10; mus_idx = mus_idx + 1) begin
        if ((i_x >= 10'd532) && (i_x < 10'd554) &&
            (i_y >= 10'd48 + mus_idx * 36) && (i_y < 10'd70 + mus_idx * 36)) begin
            mus_lamp_pixel = 1'b1;
            mus_lamp_inner = (i_x >= 10'd535) && (i_x < 10'd551) &&
                             (i_y >= 10'd51 + mus_idx * 36) && (i_y < 10'd67 + mus_idx * 36);
            mus_lamp_on = i_mus_mask[mus_idx];
            mus_lamp_group = 2'd0;
        end

        if ((i_x >= 10'd566) && (i_x < 10'd588) &&
            (i_y >= 10'd48 + mus_idx * 36) && (i_y < 10'd70 + mus_idx * 36)) begin
            mus_lamp_pixel = 1'b1;
            mus_lamp_inner = (i_x >= 10'd569) && (i_x < 10'd585) &&
                             (i_y >= 10'd51 + mus_idx * 36) && (i_y < 10'd67 + mus_idx * 36);
            mus_lamp_on = i_mus_mask[mus_idx + 10];
            mus_lamp_group = 2'd1;
        end

        if ((i_x >= 10'd600) && (i_x < 10'd622) &&
            (i_y >= 10'd48 + mus_idx * 36) && (i_y < 10'd70 + mus_idx * 36)) begin
            mus_lamp_pixel = 1'b1;
            mus_lamp_inner = (i_x >= 10'd603) && (i_x < 10'd619) &&
                             (i_y >= 10'd51 + mus_idx * 36) && (i_y < 10'd67 + mus_idx * 36);
            mus_lamp_on = i_mus_mask[mus_idx + 20];
            mus_lamp_group = 2'd2;
            mus_lamp_area_id = mus_idx;
        end
    end

    if ((i_x >= 10'd566) && (i_x < 10'd588) &&
        (i_y >= 10'd420) && (i_y < 10'd442)) begin
        mus_lamp_pixel = 1'b1;
        mus_lamp_inner = (i_x >= 10'd569) && (i_x < 10'd585) &&
                         (i_y >= 10'd423) && (i_y < 10'd439);
        mus_lamp_on = i_mus_mask[30];
        mus_lamp_group = 2'd3;
    end
end

always_comb begin
    case (mus_lamp_group)
        2'd0: begin mus_group_r = 8'hef; mus_group_g = 8'h53; mus_group_b = 8'h53; end
        2'd1: begin mus_group_r = 8'h38; mus_group_g = 8'hc7; mus_group_b = 8'he8; end
        2'd2: begin
            case (mus_lamp_area_id)
                4'd0: begin mus_group_r = 8'h2f; mus_group_g = 8'h80; mus_group_b = 8'hed; end
                4'd1: begin mus_group_r = 8'hf2; mus_group_g = 8'h5f; mus_group_b = 8'h5c; end
                4'd2: begin mus_group_r = 8'h34; mus_group_g = 8'hc7; mus_group_b = 8'h59; end
                4'd3: begin mus_group_r = 8'hff; mus_group_g = 8'hbf; mus_group_b = 8'h3f; end
                4'd4: begin mus_group_r = 8'h9b; mus_group_g = 8'h72; mus_group_b = 8'hcf; end
                4'd5: begin mus_group_r = 8'h26; mus_group_g = 8'hc6; mus_group_b = 8'hda; end
                4'd6: begin mus_group_r = 8'heb; mus_group_g = 8'h7f; mus_group_b = 8'h35; end
                4'd7: begin mus_group_r = 8'h7a; mus_group_g = 8'hc7; mus_group_b = 8'h74; end
                4'd8: begin mus_group_r = 8'hf0; mus_group_g = 8'h8d; mus_group_b = 8'hc2; end
                4'd9: begin mus_group_r = 8'h8c; mus_group_g = 8'ha0; mus_group_b = 8'hff; end
                default: begin mus_group_r = 8'h55; mus_group_g = 8'h55; mus_group_b = 8'h55; end
            endcase
        end
        default: begin mus_group_r = 8'hff; mus_group_g = 8'hb8; mus_group_b = 8'h3d; end
    endcase
end

always_comb begin
    case (area_id)
        4'd0: begin area_r = 8'h2f; area_g = 8'h80; area_b = 8'hed; end
        4'd1: begin area_r = 8'hf2; area_g = 8'h5f; area_b = 8'h5c; end
        4'd2: begin area_r = 8'h34; area_g = 8'hc7; area_b = 8'h59; end
        4'd3: begin area_r = 8'hff; area_g = 8'hbf; area_b = 8'h3f; end
        4'd4: begin area_r = 8'h9b; area_g = 8'h72; area_b = 8'hcf; end
        4'd5: begin area_r = 8'h26; area_g = 8'hc6; area_b = 8'hda; end
        4'd6: begin area_r = 8'heb; area_g = 8'h7f; area_b = 8'h35; end
        4'd7: begin area_r = 8'h7a; area_g = 8'hc7; area_b = 8'h74; end
        4'd8: begin area_r = 8'hf0; area_g = 8'h8d; area_b = 8'hc2; end
        4'd9: begin area_r = 8'h8c; area_g = 8'ha0; area_b = 8'hff; end
        default: begin area_r = 8'h55; area_g = 8'h55; area_b = 8'h55; end
    endcase
end

always_comb begin
    o_r = 8'h00;
    o_g = 8'h00;
    o_b = 8'h00;

    if (i_visible) begin
        o_r = 8'h10;
        o_g = 8'h12;
        o_b = 8'h18;

        if (i_show_map && in_board) begin
            o_r = area_r;
            o_g = area_g;
            o_b = area_b;

            if (grid_line) begin
                o_r = 8'h08;
                o_g = 8'h08;
                o_b = 8'h08;
            end

            if (bull_pixel) begin
                o_r = 8'h10;
                o_g = 8'h10;
                o_b = 8'h10;
            end

            if (no_mark_pixel) begin
                o_r = 8'hf8;
                o_g = 8'hf8;
                o_b = 8'hf8;
            end
        end

        if (next_button_pixel) begin
            if (next_button_border) begin
                o_r = 8'hf8;
                o_g = 8'hf8;
                o_b = 8'hf8;
            end else if (next_text_pixel) begin
                o_r = 8'hff;
                o_g = 8'hff;
                o_b = 8'hff;
            end else if (i_next_pressed) begin
                o_r = 8'h1f;
                o_g = 8'h8f;
                o_b = 8'h78;
            end else begin
                o_r = 8'h18;
                o_g = 8'h58;
                o_b = 8'h68;
            end
        end

        if (i_solver_busy && (i_y < 10'd20)) begin
            o_r = 8'hff;
            o_g = 8'he0;
            o_b = 8'h40;
        end else if (i_solver_done && !i_solver_unsat && (i_y < 10'd20)) begin
            o_r = 8'h20;
            o_g = 8'he0;
            o_b = 8'h80;
        end else if (i_solver_done && i_solver_unsat && (i_y < 10'd20)) begin
            o_r = 8'he0;
            o_g = 8'h20;
            o_b = 8'h40;
        end

        if (i_mus_show && mus_lamp_pixel) begin
            if (!mus_lamp_inner) begin
                o_r = mus_group_r >> 1;
                o_g = mus_group_g >> 1;
                o_b = mus_group_b >> 1;
            end else if (i_mus_busy) begin
                o_r = 8'hff;
                o_g = 8'hc0;
                o_b = 8'h30;
            end else if (i_mus_too_large) begin
                o_r = 8'he0;
                o_g = 8'h40;
                o_b = 8'he0;
            end else if (i_mus_done && mus_lamp_on) begin
                o_r = mus_group_r;
                o_g = mus_group_g;
                o_b = mus_group_b;
            end else begin
                o_r = 8'h24;
                o_g = 8'h28;
                o_b = 8'h30;
            end
        end
    end
end

endmodule
