// =========== TOOL FSMS ==============
module tool_FSM (code, Clock, Resetn, Tool, HEX5, HEX4, HEX3, HEX2, HEX1, HEX0);
    input [5:0] code; // up to 6 bits needed for tool codes
    input Clock;
    input Resetn;
    reg [2:0] y_Q;
    reg [2:0] Y_D;
    output reg [3:0] Tool; // BIT 0 = BRUSH, BIT 1 = ERASE, BIT 2 = LINE, BIT 3 = PAINT
    parameter Brush = 2'b00, Erase = 2'b01, Line = 2'b10, Paint_Bucket = 2'b11;


    always @ (*) begin
        case (y_Q)
            Brush:  if      (code == 6'b011110) Y_D = Erase;
                    else if (code == 6'b100110) Y_D = Line;
                    else if (code == 6'b100101) Y_D = Paint_Bucket;
                    else                        Y_D = Brush;
                   
            Erase:  if      (code == 6'b100110) Y_D = Line;
                    else if (code == 6'b100101) Y_D = Paint_Bucket;
                    else if (code == 6'b010110) Y_D = Brush;
                    else                        Y_D = Erase;    


            Line:   if      (code == 6'b100101) Y_D = Paint_Bucket;
                    else if (code == 6'b010110) Y_D = Brush;
                    else if (code == 6'b011110) Y_D = Erase;
                    else                        Y_D = Line;


            Paint_Bucket: if    (code == 6'b010110) Y_D = Brush;
                        else if (code == 6'b011110) Y_D = Erase;
                        else if (code == 6'b100110) Y_D = Line;
                        else                        Y_D = Paint_Bucket;
            default: Y_D = Brush;      
        endcase
    end


    // state ffs
    always @ (posedge Clock) begin
        if (!Resetn) begin
            y_Q <= Brush;
        end
        else begin
            y_Q <= Y_D;
        end
    end






    // assign fsm outputs
    always @ (*) begin
        Tool = 4'b0001;
        if (y_Q == Brush)           Tool = 4'b0001;
        if (y_Q == Erase)           Tool = 4'b0010;
        if (y_Q == Line)            Tool = 4'b0100;
        if (y_Q == Paint_Bucket)    Tool = 4'b1000;
    end


    // ============ TOOL DECODER ===============
	reg [23:0] letters;


    always @ (*) begin
        case (y_Q)
            Brush:          letters = {4'h0, 4'h1, 4'h2, 4'h3, 4'h4, 4'hB};
            Erase:          letters = {4'h5, 4'h1, 4'h6, 4'h3, 4'h5, 4'hB};
            Line:           letters = {4'h7, 4'h8, 4'h9, 4'h5, 4'hB, 4'hB};
            Paint_Bucket:   letters = {4'hA, 4'h8, 4'h7, 4'h7, 4'hB, 4'hB};
            default:        letters = {4'h0, 4'h1, 4'h2, 4'h3, 4'h3, 4'hB};
        endcase
    end

	
	seg7Tool H5 (letters[23:20]; HEX5);
    seg7Tool H4 (letters[19:16], HEX4);
    seg7Tool H3 (letters[15:12], HEX3);
    seg7Tool H2 (letters[11:8], HEX2);
    seg7Tool H1 (letters[7:4], HEX1);
    seg7Tool H0 (letters[3:0], HEX0);


endmodule


module seg7Tool (x, Display);
    input [3:0] x; // input is a 4 bit hex
    output reg [6:0] Display;
   
    // look at when each segment is on


    always @(*) begin
        case(x)
        // 4 bit hex, then display will show:
        4'h0: Display = 7'b0000011; //b
        4'h1: Display = 7'b0101111; // r
        4'h2: Display = 7'b1100011; // u
        4'h3: Display = 7'b0010010; // s
        4'h4: Display = 7'b0001011; // h
        4'h5: Display = 7'b0000110; // e
        4'h6: Display = 7'b0001000; // a
        4'h7: Display = 7'b1000111; // l
        4'h8: Display = 7'b1001111; // i
        4'h9: Display = 7'b0101011; // n
        4'hA: Display = 7'b0001110; // f
		  4'hB: Display = 7'b1111111; // blank
        endcase
    end
endmodule


