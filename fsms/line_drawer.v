module line_drawer (
    input  wire        clk,
    input  wire        resetn,
    
    // Mouse / Cursor inputs
    input  wire        enable,          // 1 when Line tool is selected
    input  wire        left_click,      // Mouse click trigger
    input  wire [9:0]  cursor_x,        // Mouse X (0 to 639)
    input  wire [8:0]  cursor_y,        // Mouse Y (0 to 479)
    
    // Outputs to VGA Adapter
    output reg  [9:0]  vga_x,
    output reg  [8:0]  vga_y,
    output reg         vga_write,
    
    // Status flag
    output wire        waiting_for_p2   // 1 when Point 1 is set, waiting for Point 2
);

    // ========================================================
    // 1. State Parameters
    // ========================================================
    parameter WAIT_P1 = 2'b00,
              WAIT_P2 = 2'b01,
              SETUP   = 2'b10,
              DRAW    = 2'b11;

    reg [1:0] y_Q, Y_D; // y_Q = Present State, Y_D = Next State

    // Coordinates (12-bit signed so negative numbers work)
    reg signed [11:0] x0, y0;
    reg signed [11:0] x1, y1;
    reg signed [11:0] cur_x, cur_y;

    // Bresenham math variables
    reg signed [11:0] dx, dy;
    reg signed [11:0] sx, sy;
    reg signed [11:0] err;

    // Click edge detector (Detects the moment the user clicks)
    reg click_prev;
    wire click_press = left_click && !click_prev;

    always @(posedge clk) begin
        if (!resetn)
            click_prev <= 1'b0;
        else
            click_prev <= left_click;
    end

    // Bresenham decision flags: should we step X, step Y, or both?
    wire step_x = (2 * err >= dy);
    wire step_y = (2 * err <= dx);

    // ========================================================
    // 2. Next State Logic
    // ========================================================
    always @(*) begin
        case (y_Q)
            WAIT_P1: begin
                if (enable && click_press) 
                    Y_D = WAIT_P2;
                else 
                    Y_D = WAIT_P1;
            end

            WAIT_P2: begin
                if (!enable)
                    Y_D = WAIT_P1;
                else if (click_press) 
                    Y_D = SETUP;
                else 
                    Y_D = WAIT_P2;
            end

            SETUP: begin
                Y_D = DRAW; // 1 clock cycle to setup, then draw
            end

            DRAW: begin
                // If we reached the end point, go back to start
                if (cur_x == x1 && cur_y == y1)
                    Y_D = WAIT_P1;
                else
                    Y_D = DRAW;
            end

            default: Y_D = WAIT_P1;
        endcase
    end

    // ========================================================
    // 3. State Flip-Flops
    // ========================================================
    always @(posedge clk) begin
        if (!resetn)
            y_Q <= WAIT_P1;
        else
            y_Q <= Y_D;
    end

    // ========================================================
    // 4. Datapath & Drawing Logic (Updated based on state 'y_Q')
    // ========================================================
    always @(posedge clk) begin
        if (!resetn) begin
            vga_write <= 1'b0;
            vga_x     <= 10'd0;
            vga_y     <= 9'd0;
            x0        <= 12'd0;
            y0        <= 12'd0;
            x1        <= 12'd0;
            y1        <= 12'd0;
            cur_x     <= 12'd0;
            cur_y     <= 12'd0;
            dx        <= 12'd0;
            dy        <= 12'd0;
            sx        <= 12'd0;
            sy        <= 12'd0;
            err       <= 12'd0;
        end else begin
            case (y_Q)
                WAIT_P1: begin
                    vga_write <= 1'b0;
                    if (enable && click_press) begin
                        x0 <= cursor_x;
                        y0 <= cursor_y;
                    end
                end

                WAIT_P2: begin
                    vga_write <= 1'b0;
                    if (click_press) begin
                        x1 <= cursor_x;
                        y1 <= cursor_y;
                    end
                end

                SETUP: begin
                    cur_x <= x0;
                    cur_y <= y0;

                    // Calculate horizontal distance (dx) and step direction (sx)
                    if (x0 < x1) begin
                        dx <= x1 - x0;
                        sx <= 12'sd1;
                    end else begin
                        dx <= x0 - x1;
                        sx <= -12'sd1;
                    end

                    // Calculate vertical distance (dy) and step direction (sy)
                    // (dy is kept negative in Bresenham's algorithm)
                    if (y0 < y1) begin
                        dy <= -(y1 - y0);
                        sy <= 12'sd1;
                    end else begin
                        dy <= -(y0 - y1);
                        sy <= -12'sd1;
                    end

                    // Initial error = dx + dy
                    if (x0 < x1 && y0 < y1)
                        err <= (x1 - x0) - (y1 - y0);
                    else if (x0 < x1 && y0 >= y1)
                        err <= (x1 - x0) - (y0 - y1);
                    else if (x0 >= x1 && y0 < y1)
                        err <= (x0 - x1) - (y1 - y0);
                    else
                        err <= (x0 - x1) - (y0 - y1);
                end

                DRAW: begin
                    vga_write <= 1'b1;
                    vga_x     <= cur_x[9:0];
                    vga_y     <= cur_y[8:0];

                    if (cur_x == x1 && cur_y == y1) begin
                        vga_write <= 1'b0; // Done plotting!
                    end else begin
                        // Step diagonally (both X and Y)
                        if (step_x && step_y) begin
                            cur_x <= cur_x + sx;
                            cur_y <= cur_y + sy;
                            err   <= err + dy + dx;
                        end
                        // Step horizontally (X only)
                        else if (step_x) begin
                            cur_x <= cur_x + sx;
                            err   <= err + dy;
                        end
                        // Step vertically (Y only)
                        else if (step_y) begin
                            cur_y <= cur_y + sy;
                            err   <= err + dx;
                        end
                    end
                end
            endcase
        end
    end

    assign waiting_for_p2 = (y_Q == WAIT_P2);

endmodule