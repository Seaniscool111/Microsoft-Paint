module mif_brush_renderer (
    input  wire       clk,
    input  wire       resetn,
    input  wire       go,
    input  wire [9:0] center_x,
    input  wire [8:0] center_y,
    output reg  [9:0] vga_x,
    output reg  [8:0] vga_y,
    output reg  [2:0] vga_color,
    output reg        vga_write
);

    localparam IDLE = 1'b0,
               DRAW = 1'b1;
    localparam [2:0] TRANSPARENT = 3'b111;

    reg        y_Q, Y_D;
    reg  [5:0] draw_idx;           // Current pixel (0..63): {y[2:0], x[2:0]}
    reg  [5:0] rom_addr;           // Pre-fetches 1 cycle ahead for synchronous ROM
    reg  [9:0] base_x;
    reg  [8:0] base_y;
    wire [2:0] rom_pixel_color;

    cursor_rom ROM_INST (
        .clk(clk),
        .addr(rom_addr),
        .color_out(rom_pixel_color)
    );

    // Next-state logic
    always @(*) begin
        if (y_Q == IDLE) begin
            if (go)
                Y_D = DRAW;
            else
                Y_D = IDLE;
        end else if (y_Q == DRAW) begin
            if (draw_idx == 6'd63)
                Y_D = IDLE;
            else
                Y_D = DRAW;
        end else begin
            Y_D = IDLE;
        end
    end

    // State register & 1-cycle-aligned ROM sweep
    always @(posedge clk) begin
        if (!resetn) begin
            y_Q       <= IDLE;
            draw_idx  <= 6'd0;
            rom_addr  <= 6'd0;
            base_x    <= 10'd0;
            base_y    <= 9'd0;
            vga_x     <= 10'd0;
            vga_y     <= 9'd0;
            vga_color <= 3'd0;
            vga_write <= 1'b0;
        end else begin
            y_Q <= Y_D;

            case (y_Q)
                IDLE: begin
                    vga_write <= 1'b0;
                    draw_idx  <= 6'd0;
                    if (go) begin
                        base_x   <= center_x;
                        base_y   <= center_y;
                        rom_addr <= 6'd1; // memory[0] is already on rom_pixel_color
                    end else begin
                        rom_addr <= 6'd0;
                    end
                end

                DRAW: begin
                    vga_x     <= base_x + {7'd0, draw_idx[2:0]};
                    vga_y     <= base_y + {6'd0, draw_idx[5:3]};
                    vga_color <= rom_pixel_color;
                    vga_write <= (rom_pixel_color != TRANSPARENT);

                    if (draw_idx == 6'd63) begin
                        draw_idx <= 6'd0;
                        rom_addr <= 6'd0;
                    end else begin
                        draw_idx <= draw_idx + 6'd1;
                        rom_addr <= rom_addr + 6'd1;
                    end
                end
            endcase
        end
    end

endmodule