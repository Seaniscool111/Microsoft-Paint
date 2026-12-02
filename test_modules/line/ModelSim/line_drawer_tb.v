`timescale 1ns / 1ps

module line_drawer_tb();

    parameter CLOCK_PERIOD = 20;

    reg        clk;
    reg        resetn;
    reg        enable;
    reg        click;
    reg  [9:0] cursor_x;
    reg  [8:0] cursor_y;
    wire [9:0] vga_x;
    wire [8:0] vga_y;
    wire       vga_write;
    wire       waiting_for_p2;

    integer errors = 0;

    initial clk = 1'b0;
    always #(CLOCK_PERIOD / 2) clk = ~clk;

    line_drawer UUT (
        .clk(clk),
        .resetn(resetn),
        .enable(enable),
        .click(click),
        .cursor_x(cursor_x),
        .cursor_y(cursor_y),
        .vga_x(vga_x),
        .vga_y(vga_y),
        .vga_write(vga_write),
        .waiting_for_p2(waiting_for_p2)
    );

    task send_click;
        input [9:0] x;
        input [8:0] y;
        begin
            @(negedge clk);
            cursor_x = x;
            cursor_y = y;
            click    = 1'b1;
            @(posedge clk);
            @(negedge clk);
            click    = 1'b0;
        end
    endtask

    task draw_and_check;
        input [9:0] x0;
        input [8:0] y0;
        input [9:0] x1;
        input [8:0] y1;
        integer dx_abs, dy_abs, expected_count, count;
        reg [9:0] first_x, last_x;
        reg [8:0] first_y, last_y;
        begin
            dx_abs = (x1 >= x0) ? (x1 - x0) : (x0 - x1);
            dy_abs = (y1 >= y0) ? (y1 - y0) : (y0 - y1);
            expected_count = ((dx_abs > dy_abs) ? dx_abs : dy_abs) + 1;

            send_click(x0, y0);
            @(negedge clk);
            if (waiting_for_p2 !== 1'b1) begin
                $display("FAIL: waiting_for_p2 should be 1 after P1 (%0d,%0d)", x0, y0);
                errors = errors + 1;
            end

            send_click(x1, y1);

            // Wait for DRAW to assert vga_write
            wait (vga_write === 1'b1);
            count = 0;
            first_x = 10'dx;
            first_y = 9'dx;

            while (vga_write === 1'b1) begin
                @(posedge clk);
                if (count == 0) begin
                    first_x = vga_x;
                    first_y = vga_y;
                end
                last_x = vga_x;
                last_y = vga_y;
                count  = count + 1;
                #1;
            end

            if (count !== expected_count) begin
                $display("FAIL (%0d,%0d)->(%0d,%0d): expected %0d pixels, got %0d",
                         x0, y0, x1, y1, expected_count, count);
                errors = errors + 1;
            end
            if (first_x !== x0 || first_y !== y0) begin
                $display("FAIL (%0d,%0d)->(%0d,%0d): first pixel (%0d,%0d)",
                         x0, y0, x1, y1, first_x, first_y);
                errors = errors + 1;
            end
            if (last_x !== x1 || last_y !== y1) begin
                $display("FAIL (%0d,%0d)->(%0d,%0d): last pixel (%0d,%0d)",
                         x0, y0, x1, y1, last_x, last_y);
                errors = errors + 1;
            end
        end
    endtask

    initial begin
        resetn   = 1'b0;
        enable   = 1'b0;
        click    = 1'b0;
        cursor_x = 10'd0;
        cursor_y = 9'd0;
        repeat (3) @(posedge clk);
        resetn = 1'b1;

        // Click while disabled should do nothing
        send_click(10'd50, 9'd50);
        @(negedge clk);
        if (waiting_for_p2 !== 1'b0) begin
            $display("FAIL: captured P1 while disabled");
            errors = errors + 1;
        end

        enable = 1'b1;

        // Horizontal (+X), Vertical (-Y), Single point, Shallow (+X,+Y), Steep (-X,-Y), Opposite (-X,+Y)
        draw_and_check(10'd10,  9'd20,  10'd25,  9'd20);
        draw_and_check(10'd40,  9'd50,  10'd40,  9'd35);
        draw_and_check(10'd100, 9'd100, 10'd100, 9'd100);
        draw_and_check(10'd10,  9'd10,  10'd20,  9'd14);
        draw_and_check(10'd300, 9'd200, 10'd295, 9'd185);
        draw_and_check(10'd200, 9'd100, 10'd185, 9'd120);

        // Cancel WAIT_P2 if enable drops
        send_click(10'd10, 9'd10);
        @(negedge clk);
        enable = 1'b0;
        @(posedge clk);
        @(negedge clk);
        if (waiting_for_p2 !== 1'b0) begin
            $display("FAIL: did not clear waiting_for_p2 when disabled");
            errors = errors + 1;
        end

        if (errors == 0)
            $display("PASS: All line_drawer tests passed.");
        else
            $display("FAIL: %0d error(s) detected.", errors);

        $stop;
    end

endmodule
