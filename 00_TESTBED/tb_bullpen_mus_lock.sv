`timescale 1ns/1ps

module tb_bullpen_mus_lock;
    logic clk = 1'b0;
    logic rst_n = 1'b0;
    logic solve_key_n = 1'b1;
    logic mus_mode = 1'b0;
    logic [9:0] mouse_x = 10'd130;
    logic [8:0] mouse_y = 9'd50;
    logic mouse_left = 1'b0;
    logic [7:0] vga_r;
    logic [7:0] vga_g;
    logic [7:0] vga_b;
    logic [17:0] ledr;
    logic [8:0] ledg;

    always #10 clk = ~clk;

    BullpenUsbMouseCore uut (
        .i_clk(clk),
        .i_rst_n(rst_n),
        .i_solve_key_n(solve_key_n),
        .i_vga_x(10'd0),
        .i_vga_y(10'd0),
        .i_vga_visible(1'b0),
        .i_mouse_x(mouse_x),
        .i_mouse_y(mouse_y),
        .i_mouse_left(mouse_left),
        .i_mouse_right(1'b0),
        .i_host_ledr(18'd0),
        .i_host_ledg(9'd0),
        .i_host_mode(1'b0),
        .i_use_host_map(1'b0),
        .i_mus_mode(mus_mode),
        .o_vga_r(vga_r),
        .o_vga_g(vga_g),
        .o_vga_b(vga_b),
        .o_ledr(ledr),
        .o_ledg(ledg)
    );

    task click_cell(input [9:0] x, input [8:0] y);
        begin
            @(negedge clk);
            mouse_x = x;
            mouse_y = y;
            mouse_left = 1'b1;
            repeat (2) @(posedge clk);
            @(negedge clk);
            mouse_left = 1'b0;
            repeat (2) @(posedge clk);
        end
    endtask

    initial begin
        repeat (3) @(posedge clk);
        rst_n = 1'b1;
        repeat (3) @(posedge clk);

        click_cell(10'd130, 9'd50);
        if (uut.player_board[0] !== 1'b1) $fatal(1, "Initial mouse placement failed");
        click_cell(10'd210, 9'd50);
        click_cell(10'd290, 9'd50);
        if ({uut.player_board[4], uut.player_board[2], uut.player_board[0]} !== 3'b111)
            $fatal(1, "Row-conflict setup failed");

        @(negedge clk);
        mus_mode = 1'b1;
        repeat (4) @(posedge clk);
        if (uut.mus_player_snapshot[0] !== 1'b1) $fatal(1, "MUS snapshot missed player board");
        if (ledg[8] !== 1'b1) $fatal(1, "LEDG8 did not report synchronized SW15");
        if (ledg[7] !== 1'b1) $fatal(1, "LEDG7 did not report MUS calculation busy");

        click_cell(10'd170, 9'd50);
        if (uut.player_board[1] !== 1'b0) $fatal(1, "Mouse changed board while MUS mode was active");

        wait (uut.mus_result_valid);
        if (uut.mus_result !== 31'h00000001)
            $fatal(1, "Expected Row 0 MUS bit, got %h", uut.mus_result);
        if (ledg[6] !== 1'b1) $fatal(1, "LEDG6 did not report a valid MUS result");
        if (ledg[5] !== 1'b0) $fatal(1, "Simple Row 0 MUS was incorrectly marked too large");
        @(negedge clk);
        mus_mode = 1'b0;
        repeat (4) @(posedge clk);
        click_cell(10'd170, 9'd50);
        if (uut.player_board[1] !== 1'b1) $fatal(1, "Mouse did not resume after MUS mode ended");

        $display("PASS: SW15 snapshots the board and locks player edits during MUS mode.");
        $finish;
    end
endmodule
