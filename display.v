module display(
    input CLOCK_50, 
    input [9:0]SW, 
    input [3:0] KEY, 

    output [7:0] VGA_R, VGA_G, VGA_B, 
    output VGA_HS, VGA_VS, VGA_BLANK_N, VGA_SYNC_N, VGA_CLK,
    output [9:0] LEDR,
	 output [6:0] HEX5, HEX4, HEX3, HEX2, HEX1, HEX0,

    inout PS2_CLK,
    inout PS2_DAT,
    inout PS2_CLK2,
    inout PS2_DAT2,
);
	
    // ==========================================
    // 1. TOOLBAR & UI PROTECTION DEFINITION
    // ==========================================
    localparam TOOLBAR_HEIGHT = 9'd40; // Toolbar spans Y = 0 to 40

    // LAYER 1: Only allow clicking tools if the mouse is on the canvas (Y > 40)
    wire in_canvas         = (y_pos[8:0] > TOOLBAR_HEIGHT);
    wire canvas_left_click = left_click && in_canvas;		// Drawing only on the canvas

    // Wires for brush_renderer, line_drawer, erase_FSM, and cursor
    wire [9:0] brush_x;
    wire [8:0] brush_y;
    wire       brush_write;

    wire [9:0] line_x;
    wire [8:0] line_y;
    wire       line_write;
    wire       waiting_for_p2;

    wire [9:0] cursor_x;
    wire [8:0] cursor_y;
    wire [2:0] cursor_color;
    wire       cursor_write;
    
    // RESET SIGNAL
    wire sys_resetn = SW[8];

    // ps2 controller wires
    wire [7:0] key_pressed;
    wire right_click;
    wire middle_click;
    wire left_click;

    wire [9:0] x_pos;
    wire [9:0] y_pos;

    // ==========================================
    // 2. PS/2 CONTROLLER
    // ==========================================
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
        .PS2_CLK(PS2_CLK2),
        .PS2_DAT(PS2_DAT2),
        .key_pressed(key_pressed)
    );
	 
    // ==========================================
    // TOOL FSM (Provides is_brush, is_erase, is_line)
    // ==========================================
    wire [3:0] active_tool;
    tool_FSM T1 (
        .code(key_pressed[5:0]),
        .Clock(CLOCK_50),
        .Resetn(sys_resetn),
        .Tool(active_tool),
		  .HEX5(HEX5),
		  .HEX4(HEX4),
		  .HEX3(HEX3),
		  .HEX2(HEX2),
		  .HEX1(HEX1),
		  .HEX0(HEX0)
		  );
	 
    wire is_brush = active_tool[0];
    wire is_erase = active_tool[1];
    wire is_line  = active_tool[2];

    // COLOUR
    wire [2:0] colour;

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
	
    wire up = (key_pressed == 8'h55);
    wire down = (key_pressed == 8'h4E);



    pen_size PEN(
		.up(up),          // CHANGE LATER TO KEYBOARD ARROW
		.down(down),		    // CHANGE LATER TO KEYBOARD ARROW
		.Clock(CLOCK_50),
		.Resetn(sys_resetn), 		// CHANGE THIS LATER TO PROPER KEY
		.z(size_led_wires),
		.size_val(current_size)		
	);

	// Connect to FPGA
    assign LEDR[9:7] = size_led_wires;
	
    // ==========================================
    // 			 BRUSH RENDERER & ERASE
    // ==========================================
	brush_renderer B (
        .clk(CLOCK_50),
        .resetn(sys_resetn),
        .go(canvas_left_click && (is_brush || is_erase)), // <--- Handles BOTH!
        .center_x(x_pos),
        .center_y(y_pos[8:0]),
        .size(current_size),
        .vga_x(brush_x),
        .vga_y(brush_y),
        .write(brush_write)
    );

    // ==========================================
    // 					LINE DRAWER
    // ==========================================
    line_drawer L1 (
        .clk(CLOCK_50),
        .resetn(sys_resetn),
        .enable(is_line),
        .left_click(canvas_left_click),       // <--- Protected to prevent UI change
        .cursor_x(x_pos),
        .cursor_y(y_pos[8:0]),
        .vga_x(line_x),
        .vga_y(line_y),
        .vga_write(line_write),
        .waiting_for_p2(waiting_for_p2)
    );

    // ==========================================
    // CURSOR RENDERER
    // ==========================================
    reg [9:0] prev_cursor_x;
    reg [8:0] prev_cursor_y;

    always @(posedge CLOCK_50) begin
        if (!sys_resetn) begin
            prev_cursor_x <= 10'd320;
            prev_cursor_y <= 9'd240;
        end else begin
            prev_cursor_x <= x_pos;
            prev_cursor_y <= y_pos[8:0];
        end
    end

    wire cursor_moved = (x_pos != prev_cursor_x) || (y_pos[8:0] != prev_cursor_y);

    mif_brush_renderer CUR (
        .clk(CLOCK_50),
        .resetn(sys_resetn),
        .go(1'b0),
        .center_x(x_pos),
        .center_y(y_pos[8:0]),
        .vga_x(cursor_x),
        .vga_y(cursor_y),
        .vga_color(cursor_color),
        .vga_write(cursor_write)
    );
	 
	 // =========================================
	 // CLEAR SCREEN
	 // ====================================
	 
	wire [9:0] clear_x;
    wire [8:0] clear_y;
    wire [2:0] clear_color;
    wire       clear_write;
    wire       clear_busy;
	 
	   reg key0_prev;
    reg rst_prev;

    always @(posedge CLOCK_50) begin
        rst_prev <= sys_resetn;                    // NOT reset-gated, so it can see the release
        if (!sys_resetn) key0_prev <= 1'b1;
        else             key0_prev <= KEY[0];
    end

    wire key0_fall      = key0_prev && !KEY[0];    // KEY0 pressed (active-low)
    wire reset_release  = sys_resetn && !rst_prev; // SW8 flipped back up

    wire clear_start = key0_fall || reset_release;


    clear_screen #(.BACKGROUND_IMAGE("./MIF/white_640x480.mif")) CLR (
        .clk(CLOCK_50),
        .resetn(sys_resetn),
        .start(clear_start),
        .vga_x(clear_x),
        .vga_y(clear_y),
        .vga_color(clear_color),
        .vga_write(clear_write),
        .busy(clear_busy)
    );
	 
	  // ==========================================
    //              PAINT BUCKET
    // ==========================================
    wire is_bucket = active_tool[3];

    reg click_prev_top;
    always @(posedge CLOCK_50) begin
        if (!sys_resetn) click_prev_top <= 1'b0;
        else             click_prev_top <= canvas_left_click;
    end

    wire [2:0] pixel_read;
    wire [9:0] fill_x;
    wire [8:0] fill_y;
    wire [2:0] fill_color;
    wire       fill_write;
    wire       fill_busy;

    wire fill_start = canvas_left_click && !click_prev_top &&
                      is_bucket && !fill_busy && !clear_busy;

    flood_fill FILL (
        .clk(CLOCK_50),
        .resetn(sys_resetn),
        .start(fill_start),
        .seed_x(x_pos),
        .seed_y(y_pos[8:0]),
        .fill_color(colour[2:0]),
        .pixel_in(pixel_read),
        .vga_x(fill_x),
        .vga_y(fill_y),
        .vga_color(fill_color),
        .vga_write(fill_write),
        .busy(fill_busy)
    );




    // ==========================================
    //           TOOL MULTIPLEXER (MUX)
    // ==========================================
    reg [9:0] tool_x;
    reg [8:0] tool_y;
    reg [2:0] tool_color;
    reg       tool_write;

        always @(*) begin
        if (clear_busy) begin
            tool_x     = clear_x;
            tool_y     = clear_y;
            tool_color = clear_color;
            tool_write = clear_write;
        end else if (fill_busy) begin                // FLOOD FILL (reads + writes)
            tool_x     = fill_x;
            tool_y     = fill_y;
            tool_color = fill_color;
            tool_write = fill_write;
        end else if (cursor_write) begin
				tool_x     = cursor_x;
				tool_y     = cursor_y;
				tool_color = cursor_color;
				tool_write  = cursor_write;
		  
		  end else if (is_line) begin				// Drawing Line
            tool_x     = line_x;
            tool_y     = line_y;
            tool_color = colour[2:0];
            tool_write = line_write;
        end else if (is_erase) begin
            tool_x     = brush_x;     
            tool_y     = brush_y;     
            tool_color = 3'b111;      	// Force White for erase
            tool_write = brush_write; 
        end else begin 					// Default to Brush
            tool_x     = brush_x;
            tool_y     = brush_y;
            tool_color = colour[2:0];
            tool_write = brush_write;
        end
    end

    // LAYER 2 (HARDWARE FIREWALL)
    wire safe_vga_write = tool_write && (tool_y > TOOLBAR_HEIGHT);
	
    // ==========================================
    // VGA OUTPUT ADAPTER   
    // ==========================================
    vga_adapter A (
        .clock(CLOCK_50),
        .resetn(sys_resetn),
        .color(tool_color),          	// Connected to MUX
        .x(tool_x), 			    	// Connected to MUX
        .y(tool_y), 					// Connected to MUX	     
        .write(safe_vga_write),			// Connected to MUX   
		  .cursor_x(x_pos),
		  .cursor_y(y_pos[8:0]),
		  .pixel_out(pixel_read),
        .VGA_R(VGA_R),
        .VGA_G(VGA_G),
        .VGA_B(VGA_B),
        .VGA_HS(VGA_HS),
        .VGA_VS(VGA_VS),
        .VGA_BLANK_N(VGA_BLANK_N),
        .VGA_SYNC_N(VGA_SYNC_N),
        .VGA_CLK(VGA_CLK)
    );
	
	// Forcing vga_adapter variables to be this (changed already though)
    defparam A.RESOLUTION = "640x480";
    defparam A.BACKGROUND_IMAGE = "./MIF/white_640x480.mif";
    defparam A.COLOR_DEPTH = 3;
		
endmodule


