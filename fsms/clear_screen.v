module clear_screen (
    input  wire        clk,
    input  wire        resetn,
    input  wire        start,          // 1-cycle pulse
    output reg  [9:0]  vga_x,
    output reg  [8:0]  vga_y,
    output wire [2:0]  vga_color,
    output wire        vga_write,
    output wire        busy
);
    localparam IDLE  = 1'b0,
               CLEAR = 1'b1;
    localparam [8:0] Y_START = 9'd41;   // first row below toolbar
    localparam [8:0] Y_LAST  = 9'd479;
    localparam [9:0] X_LAST  = 10'd639;

    reg state;

    assign vga_color = 3'b111;          // white
    assign vga_write = (state == CLEAR);
    assign busy      = (state == CLEAR);

    always @(posedge clk) begin
        if (!resetn) begin
            state <= IDLE;
            vga_x <= 10'd0;
            vga_y <= Y_START;
        end else begin
            case (state)
                IDLE: begin
                    vga_x <= 10'd0;
                    vga_y <= Y_START;
                    if (start)
                        state <= CLEAR;
                end

                CLEAR: begin
                    if (vga_x == X_LAST) begin
                        vga_x <= 10'd0;
                        if (vga_y == Y_LAST) begin
                            vga_y <= Y_START;
                            state <= IDLE;
                        end else begin
                            vga_y <= vga_y + 9'd1;
                        end
                    end else begin
                        vga_x <= vga_x + 10'd1;
                    end
                end
            endcase
        end
    end
endmodule
