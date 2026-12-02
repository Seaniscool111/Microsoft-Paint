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
    reg [9:0]  cx;
    reg [8:0]  cy;
    reg [1:0]  nbr;                     // 0=right 1=left 2=down 3=up
    reg [15:0] sp;                      // stack pointer (# of entries)
    wire       full = &sp;

    // ---------------- stack RAM (65536 x 19 bits) ----------------
    (* ramstyle = "M10K, no_rw_check" *) reg [18:0] stack_mem [0:65535];
    reg [18:0] stack_q;
    wire       stack_we = (state == SEED_WR) || (state == NBR_WR);

    always @(posedge clk) begin
        if (stack_we) stack_mem[sp] <= {vga_y, vga_x};
        stack_q <= stack_mem[sp - 16'd1];          // always reads top of stack
    end

    assign vga_color = fcol;
    assign vga_write = stack_we;                    // paint exactly when pushing
    assign busy      = (state != IDLE);

    always @(posedge clk) begin
        if (!resetn) begin
            state <= IDLE;
            sp    <= 16'd0;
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
                    vga_x <= seed_x;
                    vga_y <= seed_y;
                    fcol  <= fill_color;
                    sp    <= 16'd0;
                    state <= SEED_WAIT;
                end

                SEED_WAIT: state <= SEED_CHK;           // RAM read latency

                SEED_CHK: begin
                    if (pixel_in == fcol) state <= IDLE; // already that colour
                    else begin
                        target <= pixel_in;
                        state  <= SEED_WR;
                    end
                end

                SEED_WR: begin                          // paint + push seed
                    sp    <= sp + 16'd1;
                    state <= POP_REQ;
                end

                POP_REQ: state <= (sp == 16'd0) ? IDLE : POP_USE;

                POP_USE: begin                          // stack_q = top entry
                    cx    <= stack_q[9:0];
                    cy    <= stack_q[18:10];
                    sp    <= sp - 16'd1;
                    nbr   <= 2'd0;
                    state <= NBR_SET;
                end

                NBR_SET: begin
                    state <= NBR_WAIT;
                    case (nbr)
                        2'd0: if (cx != 10'd639) begin vga_x <= cx + 10'd1; vga_y <= cy; end
                              else state <= NBR_NEXT;
                        2'd1: if (cx != 10'd0)   begin vga_x <= cx - 10'd1; vga_y <= cy; end
                              else state <= NBR_NEXT;
                        2'd2: if (cy != 9'd479)  begin vga_x <= cx; vga_y <= cy + 9'd1; end
                              else state <= NBR_NEXT;
                        2'd3: if (cy >  Y_MIN)   begin vga_x <= cx; vga_y <= cy - 9'd1; end
                              else state <= NBR_NEXT;
                    endcase
                end

                NBR_WAIT: state <= NBR_CHK;             // RAM read latency

                NBR_CHK: state <= (pixel_in == target && !full) ? NBR_WR : NBR_NEXT;

                NBR_WR: begin                           // paint + push neighbour
                    sp    <= sp + 16'd1;
                    state <= NBR_NEXT;
                end

                NBR_NEXT: begin
                    if (nbr == 2'd3) state <= POP_REQ;
                    else begin
                        nbr   <= nbr + 2'd1;
                        state <= NBR_SET;
                    end
                end

                default: state <= IDLE;
            endcase
        end
    end
endmodule
