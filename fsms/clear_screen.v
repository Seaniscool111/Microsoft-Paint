
module clear_screen #(
    parameter BACKGROUND_IMAGE = "./MIF/white_640x480.mif"
)(
    input  wire        clk,
    input  wire        resetn,
    input  wire        start,          // 1-cycle pulse
    output reg  [9:0]  vga_x,
    output reg  [8:0]  vga_y,
    output wire [2:0]  vga_color,      // pixel from the background MIF
    output wire        vga_write,
    output wire        busy
);
    localparam IDLE  = 1'b0,
               CLEAR = 1'b1;
    localparam [8:0]  Y_START    = 9'd41;      // first row below toolbar
    localparam [18:0] ADDR_START = 19'd26240;  // 41 * 640
    localparam [18:0] ADDR_LAST  = 19'd307199; // 480*640 - 1

    reg        state;
    reg [9:0]  x_cnt;
    reg [8:0]  y_cnt;
    reg [18:0] addr;
    reg        write_d;                  // pipeline stage for the ROM's 1-cycle read

    // Background ROM (same MIF as the VGA adapter)
    wire [2:0] rom_q;
    altsyncram bg_rom (
        .clock0    (clk),
        .address_a (addr),
        .q_a       (rom_q),
        .wren_a    (1'b0),
        .data_a    (3'b000)
    );
    defparam
        bg_rom.operation_mode          = "ROM",
        bg_rom.width_a                 = 3,
        bg_rom.widthad_a               = 19,
        bg_rom.numwords_a              = 307200,
        bg_rom.outdata_reg_a           = "UNREGISTERED",
        bg_rom.address_aclr_a          = "NONE",
        bg_rom.clock_enable_input_a    = "BYPASS",
        bg_rom.clock_enable_output_a   = "BYPASS",
        bg_rom.intended_device_family  = "Cyclone V",
        bg_rom.lpm_type                = "altsyncram",
        bg_rom.init_file               = BACKGROUND_IMAGE;

    assign vga_color = rom_q;
    assign vga_write = write_d;
    assign busy      = (state == CLEAR) || write_d;   // stays high until the last pixel is out

    always @(posedge clk) begin
        if (!resetn) begin
            state   <= IDLE;
            x_cnt   <= 10'd0;
            y_cnt   <= Y_START;
            addr    <= ADDR_START;
            write_d <= 1'b0;
            vga_x   <= 10'd0;
            vga_y   <= Y_START;
        end else begin
            // Output stage: coords delayed 1 cycle to line up with rom_q
            vga_x   <= x_cnt;
            vga_y   <= y_cnt;
            write_d <= (state == CLEAR);

            case (state)
                IDLE: begin
                    x_cnt <= 10'd0;
                    y_cnt <= Y_START;
                    addr  <= ADDR_START;
                    if (start)
                        state <= CLEAR;
                end

                CLEAR: begin
                    if (addr == ADDR_LAST) begin
                        state <= IDLE;
                    end else begin
                        addr <= addr + 19'd1;
                        if (x_cnt == 10'd639) begin
                            x_cnt <= 10'd0;
                            y_cnt <= y_cnt + 9'd1;
                        end else begin
                            x_cnt <= x_cnt + 10'd1;
                        end
                    end
                end
            endcase
        end
    end
endmodule

