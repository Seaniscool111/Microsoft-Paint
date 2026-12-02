`timescale 1ns / 1ps

module display_tb();

    parameter CLOCK_PERIOD = 20; // 50 MHz clock has a 20ns period

    reg [9:0] SW;
    reg [3:0] KEY; // Active-low buttons
    reg       CLOCK_50;

    wire [7:0] VGA_R, VGA_G, VGA_B;
    wire       VGA_HS, VGA_VS, VGA_BLANK_N, VGA_SYNC_N, VGA_CLK;
    wire [9:0] LEDR;
    wire       PS2_CLK, PS2_DAT;

    // Pullups for idle PS/2 lines
    pullup(PS2_CLK);
    pullup(PS2_DAT);

    initial CLOCK_50 = 1'b0;
    always #(CLOCK_PERIOD / 2) CLOCK_50 = ~CLOCK_50;

    // Small debounce count so button presses register within a short sim
    display #(.DEBOUNCE_MAX(20'd2)) U1 (
        .CLOCK_50(CLOCK_50),
        .SW(SW),
        .KEY(KEY),
        .VGA_R(VGA_R),
        .VGA_G(VGA_G),
        .VGA_B(VGA_B),
        .VGA_HS(VGA_HS),
        .VGA_VS(VGA_VS),
        .VGA_BLANK_N(VGA_BLANK_N),
        .VGA_SYNC_N(VGA_SYNC_N),
        .VGA_CLK(VGA_CLK),
        .LEDR(LEDR),
        .PS2_CLK(PS2_CLK),
        .PS2_DAT(PS2_DAT)
    );

    task press_key;
        input integer idx;
        begin
            KEY[idx] = 1'b0;
            repeat (6) @(posedge CLOCK_50);
            KEY[idx] = 1'b1;
            repeat (6) @(posedge CLOCK_50);
        end
    endtask

    initial begin
        // SW[8]=0 (resetn=0), SW[0]=1 (PS2 reset=1), SW[2]=1 (test mode), SW[1]=1 (force line tool)
        SW  = 10'b00_0000_0111;
        KEY = 4'b1111;
        repeat (4) @(posedge CLOCK_50);

        // Release resets
        SW[8] = 1'b1;
        SW[0] = 1'b0;
        repeat (4) @(posedge CLOCK_50);

        // Click P1 at default test_x=100, test_y=100 -> LEDR[0] (waiting_for_p2) should go 1
        press_key(1);
        $display("After P1 click: waiting_for_p2=%b test_x=%0d test_y=%0d",
                 LEDR[0], U1.test_x, U1.test_y);

        // Move X (+40) and Y (+30) -> (140, 130)
        press_key(2);
        press_key(3);

        // Click P2 at (140, 130) -> should draw line and clear waiting_for_p2
        press_key(1);
        repeat (60) @(posedge CLOCK_50);

        $display("After P2 draw: waiting_for_p2=%b line_write=%b",
                 LEDR[0], U1.line_write);
        $stop;
    end

endmodule
