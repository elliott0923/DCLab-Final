module BullpenSramMapStore (
    input  logic        i_clk,
    input  logic        i_rst_n,
    input  logic        i_read_start,
    output logic        o_init_done,
    output logic        o_read_busy,
    output logic        o_read_done,
    output logic [399:0] o_area_map,

    output logic [19:0] o_sram_addr,
    inout  wire  [15:0] io_sram_dq,
    output logic        o_sram_ce_n,
    output logic        o_sram_lb_n,
    output logic        o_sram_oe_n,
    output logic        o_sram_ub_n,
    output logic        o_sram_we_n
);

localparam S_INIT_WRITE = 3'd0;
localparam S_IDLE       = 3'd1;
localparam S_READ_SETUP = 3'd2;
localparam S_READ_HOLD  = 3'd3;
localparam S_READ_CAP   = 3'd4;
localparam S_READ_DONE  = 3'd5;

logic [2:0] state;
logic [6:0] idx;
logic [399:0] rom_area_map;
logic [15:0] sram_dq_out;
logic sram_drive;
logic [3:0] rom_cell;

assign io_sram_dq = sram_drive ? sram_dq_out : 16'hzzzz;
assign rom_cell = rom_area_map[idx * 4 +: 4];

BullpenMapRom map_rom (
    .o_area_map(rom_area_map)
);

always_ff @(posedge i_clk or negedge i_rst_n) begin
    if (!i_rst_n) begin
        state <= S_INIT_WRITE;
        idx <= 7'd0;
        o_area_map <= 400'd0;
        o_init_done <= 1'b0;
        o_read_busy <= 1'b0;
        o_read_done <= 1'b0;
        o_sram_addr <= 20'd0;
        sram_dq_out <= 16'd0;
        sram_drive <= 1'b0;
        o_sram_ce_n <= 1'b1;
        o_sram_lb_n <= 1'b0;
        o_sram_oe_n <= 1'b1;
        o_sram_ub_n <= 1'b1;
        o_sram_we_n <= 1'b1;
    end else begin
        o_read_done <= 1'b0;

        case (state)
            S_INIT_WRITE: begin
                o_sram_addr <= {13'd0, idx};
                sram_dq_out <= {12'd0, rom_cell};
                sram_drive <= 1'b1;
                o_sram_ce_n <= 1'b0;
                o_sram_lb_n <= 1'b0;
                o_sram_ub_n <= 1'b1;
                o_sram_oe_n <= 1'b1;
                o_sram_we_n <= 1'b0;

                if (idx == 7'd99) begin
                    idx <= 7'd0;
                    o_init_done <= 1'b1;
                    state <= S_IDLE;
                end else begin
                    idx <= idx + 7'd1;
                end
            end

            S_IDLE: begin
                sram_drive <= 1'b0;
                o_sram_ce_n <= 1'b1;
                o_sram_lb_n <= 1'b0;
                o_sram_ub_n <= 1'b1;
                o_sram_oe_n <= 1'b1;
                o_sram_we_n <= 1'b1;
                o_read_busy <= 1'b0;

                if (i_read_start && o_init_done) begin
                    idx <= 7'd0;
                    o_read_busy <= 1'b1;
                    state <= S_READ_SETUP;
                end
            end

            S_READ_SETUP: begin
                o_sram_addr <= {13'd0, idx};
                sram_drive <= 1'b0;
                o_sram_ce_n <= 1'b0;
                o_sram_lb_n <= 1'b0;
                o_sram_ub_n <= 1'b1;
                o_sram_oe_n <= 1'b0;
                o_sram_we_n <= 1'b1;
                state <= S_READ_HOLD;
            end

            S_READ_HOLD: begin
                state <= S_READ_CAP;
            end

            S_READ_CAP: begin
                o_area_map[idx * 4 +: 4] <= io_sram_dq[3:0];
                if (idx == 7'd99) begin
                    idx <= 7'd0;
                    o_read_busy <= 1'b0;
                    state <= S_READ_DONE;
                end else begin
                    idx <= idx + 7'd1;
                    state <= S_READ_SETUP;
                end
            end

            S_READ_DONE: begin
                o_read_done <= 1'b1;
                state <= S_IDLE;
            end

            default: begin
                state <= S_INIT_WRITE;
            end
        endcase
    end
end

endmodule
