module cursor_rom (
    input  wire       clk,
    input  wire [5:0] addr,      // 0 to 63 for an 8x8 image
    output reg  [2:0] color_out
);

    // 64-word x 3-bit ROM initialized from cursor.mif during Quartus synthesis
    (* ram_init_file = "../MIF/cursor.mif" *) reg [2:0] memory [0:63];

    // Synchronous read (1 clock cycle delay)
    always @(posedge clk) begin
        color_out <= memory[addr];
    end

endmodule