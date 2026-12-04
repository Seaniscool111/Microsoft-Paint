module flood_fill (
    input  wire        clk,
    input  wire        resetn,
    input  wire        start,          // 1-cycle pulse
    input  wire [9:0]  seed_x,
    input  wire [8:0]  seed_y,
    input  wire [2:0]  fill_color,
    input  wire [2:0]  pixel_in,       // pixel_out from vga_adapter
    output reg  [9:0]  vga_x,
    output reg  [8:0]  vga_y,
    output wire [2:0]  vga_color,
    output wire        vga_write,
    output wire        busy
);
    localparam IDLE     = 4'd0,
               SEED_WAIT= 4'd1,
               SEED_CHK = 4'd2,
               SEED_WR  = 4'd3,
               POP_REQ  = 4'd4,
               POP_USE  = 4'd5,
               NBR_SET  = 4'd6,
               NBR_WAIT = 4'd7,
               NBR_CHK  = 4'd8,
               NBR_WR   = 4'd9,
               NBR_NEXT = 4'd10;

    localparam [8:0] Y_MIN = 9'd41;     // first canvas row (below toolbar)

    reg [3:0]  state;
    reg [2:0]  fcol, target;
    reg [9:0]  cx; // current x
    reg [8:0]  cy; // current y
    reg [1:0]  nbr;                     // 0=right 1=left 2=down 3=up
    reg [15:0] sp;                      // stack pointer (# of entries)
    wire       full = &sp;

    // ---------------- stack RAM (65536 x 19 bits) ----------------
    (* ramstyle = "M10K, no_rw_check" *) reg [18:0] stack_mem [0:65535];
    reg [18:0] stack_q;

    // ONLY WRITE IF ITS SEED_WR OR NBR_WR
    wire       stack_we = (state == SEED_WR) || (state == NBR_WR);

    always @(posedge clk) begin
        if (stack_we) stack_mem[sp] <= {vga_y, vga_x};
        stack_q <= stack_mem[sp - 16'd1];          // always reads top of stack
    end

// =============== ASSIGN VGA OUTPUTS ====================
    assign vga_color = fcol; // constant for the whole fill
    assign vga_write = stack_we;      // paint exactly when pushing
                                      // happens for SEED_WR and NBR_WR
    assign busy      = (state != IDLE);

    always @(posedge clk) begin
        if (!resetn) begin
            state <= IDLE; // IDLE
            sp    <= 16'd0; // stack is EMPTY
            vga_x <= 10'd0; 
            vga_y <= Y_MIN;
            fcol  <= 3'd0; 
            target<= 3'd0;
            cx    <= 10'd0;
            cy    <= Y_MIN;
            nbr   <= 2'd0;
        end else begin
            case (state)
                IDLE: if (start) begin
                    vga_x <= seed_x; // starting pixel x
                    vga_y <= seed_y; // starting pixel y
                    fcol  <= fill_color; // colour we want to fill ex, red
                    sp    <= 16'd0; // stack of pixels to be painted > curently 0
                    state <= SEED_WAIT; // move to next state
                end

                SEED_WAIT: state <= SEED_CHK;           // RAM read latency

                SEED_CHK: begin
                    if (pixel_in == fcol) begin 
                        state <= IDLE; // already that colour
                    end
                    else begin // current pixel is NOT that colour already
                        target <= pixel_in; // set target as the colour CURRENTLY stored at the pixel, ex white 
                        state  <= SEED_WR; // move to next state
                    end
                end

                SEED_WR: begin                          // paint + push seed
                    sp    <= sp + 16'd1; // increment stack 
                    state <= POP_REQ; // 
                end

                POP_REQ: state <= (sp == 16'd0) ? IDLE : POP_USE;

                POP_USE: begin                          // stack_q = top entry
                    cx    <= stack_q[9:0]; // x coord of the popped pixel
                    cy    <= stack_q[18:10]; // y coord of the popped pixel
                    sp    <= sp - 16'd1; // decrement stack
                    nbr   <= 2'd0; // right neighbour
                    state <= NBR_SET; // check neighbours
                end

                NBR_SET: begin
                    state <= NBR_WAIT;
                    case (nbr)
                        // RIGHT -- change current x, y to the RIGHT pixel
                        2'd0: if (cx != 10'd639) begin vga_x <= cx + 10'd1; vga_y <= cy; end // NOT at boundary
                              else state <= NBR_NEXT; // AT BOUNDARY

                        // LEFT -- change current x, y to the LEFT pixel
                        2'd1: if (cx != 10'd0)   begin vga_x <= cx - 10'd1; vga_y <= cy; end
                              else state <= NBR_NEXT;

                        // DOWN -- change current x, y to the DOWN pixel
                        2'd2: if (cy != 9'd479)  begin vga_x <= cx; vga_y <= cy + 9'd1; end
                              else state <= NBR_NEXT;
                        
                        // UP -- change current x, y to the UP pixel
                        2'd3: if (cy >  Y_MIN)   begin vga_x <= cx; vga_y <= cy - 9'd1; end
                              else state <= NBR_NEXT;
                    endcase
                end

                NBR_WAIT: state <= NBR_CHK;             // RAM read latency

                // check neighbours
                // if current pixel colour we are looking at is = target colour (white)
                // AND stack is not full yet
                // go to nbr_wr and paint and push else go to next nbr
                NBR_CHK: state <= (pixel_in == target && !full) ? NBR_WR : NBR_NEXT;

                NBR_WR: begin                           // paint + push neighbour
                    sp    <= sp + 16'd1;   // increment stack
                    state <= NBR_NEXT;
                end

                NBR_NEXT: begin
                    if (nbr == 2'd3) state <= POP_REQ; // finihsed looking at last nbr, so go to popreq to take pixel off stack
                    else begin
                        nbr   <= nbr + 2'd1; // increment a nbr
                        state <= NBR_SET;
                    end
                end

                default: state <= IDLE;
            endcase
        end
    end
endmodule
