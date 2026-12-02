module display #(
    parameter [19:0] DEBOUNCE_MAX = 20'd500_000  // ~10ms at 50MHz; override small in sim
)(
    input CLOCK_50, 
    input [9:0]SW, 
    input [3:0] KEY, 

    output [7:0] VGA_R, VGA_G, VGA_B, 
    output VGA_HS, VGA_VS, VGA_BLANK_N, VGA_SYNC_N, VGA_CLK,
    output [9:0] LEDR,

    inout PS2_CLK,
    inout PS2_DAT
);
	
	// Wires for brush_renderer & line_drawer
	wire [9:0] brush_x;
	wire [8:0] brush_y;
	wire brush_write;

	wire [9:0] line_x;
	wire [8:0] line_y;
	wire line_write;
	wire waiting_for_p2;

	wire [9:0] erase_x;
	wire [8:0] erase_y;
	wire erase_write;
	wire [8:0] erase_colour;

	wire [9:0] cursor_x;
	wire [8:0] cursor_y;
	wire [2:0] cursor_color;
	wire cursor_write;
    
	// RESET ALL (active-low for VGA/FSMs)
	wire sys_resetn = SW[8];

 // ps2 controller wires
    wire [7:0] key_pressed;
    wire right_click;
    wire middle_click;
    wire left_click;

    wire [9:0] x_pos;
    wire [9:0] y_pos;


// ================= PS2 CONTROLLER ==============


    mouse M1 (
        .CLOCK_50(CLOCK_50),
        .SW(SW),
        .PS2_CLK(PS2_CLK),
        .PS2_DAT(PS2_DAT),

        .right_click(right_click),
        .middle_click(middle_click),
        .left_click(left_click),
        .x_position(x_pos),
        .y_position(y_pos)
    );
	 
	 
	 keyboard K1 (
		.CLOCK_50(CLOCK_50),
		.SW(SW),
		.PS2_CLK(PS2_CLK),
		.PS2_DAT(PS2_DAT),
		.key_pressed(key_pressed)
	 );
	 
	 // COLOUR
	 wire [8:0] colour;

    colour_FSM C1 (
        .code(key_pressed),
        .Clock(CLOCK_50),
        .Resetn(sys_resetn),
        .Colour(colour)
    );
	 
	 
	// ==========================================
   // 				PEN SIZE MODULE
   // ==========================================
	wire [2:0] current_size;
	wire [2:0] size_led_wires;
	
	// pen_size detects 1->0 transitions (active-low)
	wire up_n   = ~(key_pressed == 8'h55);
	wire down_n = ~(key_pressed == 8'h4E);
	
	pen_size PEN(
		.up(up_n),
		.down(down_n),
		.Clock(CLOCK_50),
		.Resetn(sys_resetn),
		.z(size_led_wires),
		.size_val(current_size)		
	);

	// ==========================================
	// 				TOOL FSM
	// ==========================================
	wire [3:0] active_tool;
	wire [5:0] tool_code = (key_pressed[7:6] == 2'b00) ? key_pressed[5:0] : 6'b000000;

	tool_FSM T1 (
		.code(tool_code),
		.Clock(CLOCK_50),
		.Resetn(sys_resetn),
		.Tool(active_tool)
	);

	// SW[1] = 1 forces Line tool active for testing without keyboard
	wire force_line = SW[1];
	wire is_line    = force_line || active_tool[2];
	wire is_erase   = !force_line && active_tool[1];
	wire is_brush   = !force_line && active_tool[0];

	// ==========================================
	//   HARDWARE TEST MODE (SW[2] = 1)
	//   KEY[1] = click, KEY[2] = +X, KEY[3] = +Y
	// ==========================================
	wire test_click;
	wire test_step_x_btn;
	wire test_step_y_btn;

	key_debouncer #(.DEBOUNCE_MAX(DEBOUNCE_MAX)) DB_CLICK (
		.clk(CLOCK_50), .resetn(sys_resetn), .key_n(KEY[1]), .pressed(test_click)
	);
	key_debouncer #(.DEBOUNCE_MAX(DEBOUNCE_MAX)) DB_STEP_X (
		.clk(CLOCK_50), .resetn(sys_resetn), .key_n(KEY[2]), .pressed(test_step_x_btn)
	);
	key_debouncer #(.DEBOUNCE_MAX(DEBOUNCE_MAX)) DB_STEP_Y (
		.clk(CLOCK_50), .resetn(sys_resetn), .key_n(KEY[3]), .pressed(test_step_y_btn)
	);

	reg test_step_x_prev, test_step_y_prev;
	reg [9:0] test_x;
	reg [8:0] test_y;

	always @(posedge CLOCK_50) begin
		if (!sys_resetn) begin
			test_step_x_prev <= 1'b0;
			test_step_y_prev <= 1'b0;
			test_x <= 10'd100;
			test_y <= 9'd100;
		end else begin
			test_step_x_prev <= test_step_x_btn;
			test_step_y_prev <= test_step_y_btn;

			if (test_step_x_btn && !test_step_x_prev)
				test_x <= (test_x >= 10'd600) ? 10'd40 : (test_x + 10'd40);
			if (test_step_y_btn && !test_step_y_prev)
				test_y <= (test_y >= 9'd450) ? 9'd30 : (test_y + 9'd30);
		end
	end

	wire       test_mode    = SW[2];
	wire [9:0] active_x     = test_mode ? test_x      : x_pos;
	wire [8:0] active_y     = test_mode ? test_y      : y_pos[8:0];
	wire       active_click = test_mode ? test_click  : left_click;

    // ==========================================
    // 					BRUSH RENDERER
    // ==========================================
	brush_renderer B (
		.clk(CLOCK_50),
		.resetn(sys_resetn),
		.go(active_click && is_brush),
		.center_x(active_x),
		.center_y(active_y),
		.size(current_size),
		.vga_x(brush_x),
		.vga_y(brush_y),
		.write(brush_write));

    // ==========================================
    // 					LINE DRAWER
    // ==========================================
	line_drawer L1 (
		.clk(CLOCK_50),
		.resetn(sys_resetn),
		.enable(is_line),
		.left_click(active_click),
		.cursor_x(active_x),
		.cursor_y(active_y),
		.vga_x(line_x),
		.vga_y(line_y),
		.vga_write(line_write),
		.waiting_for_p2(waiting_for_p2)
	);

    // ==========================================
    // 					ERASE FSM
    // ==========================================
	erase_FSM E1 (
		.clk(CLOCK_50),
		.resetn(sys_resetn),
		.enable(is_erase),
		.left_click(active_click),
		.cursor_x(active_x),
		.cursor_y(active_y),
		.size(current_size),
		.vga_x(erase_x),
		.vga_y(erase_y),
		.vga_write(erase_write),
		.Colour(erase_colour)
	);

    // ==========================================
    // 				CURSOR RENDERER
    // ==========================================
	reg [9:0] prev_cursor_x;
	reg [8:0] prev_cursor_y;

	always @(posedge CLOCK_50) begin
		if (!sys_resetn) begin
			prev_cursor_x <= 10'd320;
			prev_cursor_y <= 9'd240;
		end else begin
			prev_cursor_x <= active_x;
			prev_cursor_y <= active_y;
		end
	end

	wire cursor_moved = (active_x != prev_cursor_x) || (active_y != prev_cursor_y);

	mif_brush_renderer CUR (
		.clk(CLOCK_50),
		.resetn(sys_resetn),
		.go(cursor_moved),
		.center_x(active_x),
		.center_y(active_y),
		.vga_x(cursor_x),
		.vga_y(cursor_y),
		.vga_color(cursor_color),
		.vga_write(cursor_write)
	);

	// ==========================================
	// 				VGA OUTPUT MUX & ADAPTER
	// ==========================================
	wire [2:0] colour_3bit       = {colour[8], colour[5], colour[2]};
	wire [2:0] erase_colour_3bit = {erase_colour[8], erase_colour[5], erase_colour[2]};

	wire       tool_write  = is_line ? line_write : (is_erase ? erase_write       : brush_write);
	wire [9:0] tool_x      = is_line ? line_x     : (is_erase ? erase_x           : brush_x);
	wire [8:0] tool_y      = is_line ? line_y     : (is_erase ? erase_y           : brush_y);
	wire [2:0] tool_colour = is_erase ? erase_colour_3bit : colour_3bit;

	wire       vga_write_mux  = tool_write ? 1'b1        : cursor_write;
	wire [9:0] vga_x_mux      = tool_write ? tool_x      : cursor_x;
	wire [8:0] vga_y_mux      = tool_write ? tool_y      : cursor_y;
	wire [2:0] vga_colour_mux = tool_write ? tool_colour : cursor_color;

	// Debug LEDs
	assign LEDR[9:7] = size_led_wires;
	assign LEDR[6:3] = active_tool;
	assign LEDR[2]   = active_click;
	assign LEDR[1]   = vga_write_mux;
	assign LEDR[0]   = waiting_for_p2;
	
	vga_adapter A (
		.clock(CLOCK_50),
		.resetn(sys_resetn),
		.color(vga_colour_mux),
		.x(vga_x_mux), 			
		.y(vga_y_mux), 			
		.write(vga_write_mux),		
		.VGA_R(VGA_R),
		.VGA_G(VGA_G),
		.VGA_B(VGA_B),
		.VGA_HS(VGA_HS),
		.VGA_VS(VGA_VS),
		.VGA_BLANK_N(VGA_BLANK_N),
		.VGA_SYNC_N(VGA_SYNC_N),
		.VGA_CLK(VGA_CLK));
	
	// Forcing vga_adapter variables to be this (changed already though)
	defparam A.RESOLUTION = "640x480";
	defparam A.BACKGROUND_IMAGE = "./MIF/white_640x480.mif";
	defparam A.COLOR_DEPTH = 3;
		
endmodule

// Synchronizes and debounces an active-low DE1-SoC KEY input -> active-high pressed
module key_debouncer #(
    parameter [19:0] DEBOUNCE_MAX = 20'd500_000
)(
    input  wire clk,
    input  wire resetn,
    input  wire key_n,
    output reg  pressed
);
    reg sync_0, sync_1;
    reg [19:0] cnt;

    always @(posedge clk) begin
        if (!resetn) begin
            sync_0  <= 1'b1;
            sync_1  <= 1'b1;
            cnt     <= 20'd0;
            pressed <= 1'b0;
        end else begin
            sync_0 <= key_n;
            sync_1 <= sync_0;

            if ((~sync_1) == pressed) begin
                cnt <= 20'd0;
            end else if (cnt >= DEBOUNCE_MAX) begin
                pressed <= ~sync_1;
                cnt     <= 20'd0;
            end else begin
                cnt <= cnt + 20'd1;
            end
        end
    end
endmodule


