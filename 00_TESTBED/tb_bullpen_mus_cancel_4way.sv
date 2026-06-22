`timescale 1ns/1ps

module tb_bullpen_mus_cancel_4way;
    logic clk = 1'b0;
    logic rst_n = 1'b0;
    logic mus_mode = 1'b0;
    logic mouse_left = 1'b0;
    logic [7:0] vga_r, vga_g, vga_b;
    logic [17:0] ledr;
    logic [8:0] ledg;

    always #10 clk = ~clk;

    BullpenUsbMouseCore uut (
        .i_clk(clk),
        .i_rst_n(rst_n),
        .i_solve_key_n(1'b1),
        .i_vga_x(10'd0),
        .i_vga_y(10'd0),
        .i_vga_visible(1'b0),
        .i_mouse_x(10'd130),
        .i_mouse_y(9'd50),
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

    initial begin
        repeat (3) @(posedge clk);
        rst_n = 1'b1;
        repeat (3) @(posedge clk);

        @(negedge clk);
        mus_mode = 1'b1;
        wait (uut.mus_active);
        repeat (8) @(posedge clk);

        @(negedge clk);
        mus_mode = 1'b0;
        repeat (4) @(posedge clk);
        if (uut.mus_active !== 1'b0)
            $fatal(1, "SW15 off did not cancel the 4-way MUS search");
        if (uut.mus_result_valid !== 1'b0)
            $fatal(1, "Cancelled MUS search exposed a result");

        @(negedge clk);
        mouse_left = 1'b1;
        repeat (2) @(posedge clk);
        @(negedge clk);
        mouse_left = 1'b0;
        repeat (2) @(posedge clk);
        if (uut.player_board[0] !== 1'b1)
            $fatal(1, "Mouse editing did not resume after MUS cancellation");

        $display("PASS: SW15 immediately cancels the 4-way MUS search.");
        $finish;
    end
endmodule
