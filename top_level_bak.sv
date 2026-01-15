module top_level (
    input  wire        clk,
    input  wire        rst_n,

    /* Seven segment displays */
    output wire [6:0]  HEX0,
    output wire [6:0]  HEX1,
    output wire [6:0]  HEX2,
    output wire [6:0]  HEX3,

    /* SDRAM interface */
    output [12:0] addr,
    output [1:0]  bank_addr,
    inout  [15:0] data,
    output        clock_enable,
    output        cs_n,
    output        ras_n,
    output        cas_n,
    output        we_n,
    output        data_mask_low,
    output        data_mask_high
);

    /* SDRAM controller interface */
    reg  [23:0] wr_addr, rd_addr;
    reg  [15:0] wr_data;
    reg         wr_enable, rd_enable;
    wire [15:0] rd_data;
    wire        rd_ready;
    wire        busy;
	 reg [4:0] dbg_state;

    /* Display register */
    reg [15:0] display_value;

    /* SDRAM controller instance */
    sdram_controller u_sdram (
        .wr_addr(wr_addr),
        .wr_data(wr_data),
        .wr_enable(wr_enable),

        .rd_addr(rd_addr),
        .rd_data(rd_data),
        .rd_ready(rd_ready),
        .rd_enable(rd_enable),
		  
		  .dbg_state(dbg_state),

        .busy(busy),
        .rst_n(rst_n),
        .clk(clk),

        .addr(addr),
        .bank_addr(bank_addr),
        .data(data),
        .clock_enable(clock_enable),
        .cs_n(cs_n),
        .ras_n(ras_n),
        .cas_n(cas_n),
        .we_n(we_n),
        .data_mask_low(data_mask_low),
        .data_mask_high(data_mask_high)
    );

    /* Seven segment display */
    show_16bit_hex u_display (
        .value(display_value),
        .HEX0(HEX0),
        .HEX1(HEX1),
        .HEX2(HEX2),
        .HEX3(HEX3)
    );
	 
    /* ---------------- FSM ---------------- */
    typedef enum logic [2:0] {
        ST_INIT,
        ST_WRITE,
        ST_WRITE_WAIT,
        ST_READ_REQ,
        ST_READ_WAIT,
        ST_DONE
    } state_t;

    state_t state;
    reg [1:0] index;

    /* ---------------- MAIN FSM ---------------- */
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= ST_INIT;
            index <= 0;
            wr_enable <= 0;
            rd_enable <= 0;
            display_value <= 16'h0000;
        end else begin
            case (state)

            /* -------- INIT -------- */
            ST_INIT: begin
                index <= 0;
                state <= ST_WRITE;
            end

            /* -------- WRITE ALL DATA -------- */
            ST_WRITE: begin
                wr_enable <= 1'b1;
                wr_addr   <= index * 2;

                case (index)
                    2'd0: wr_data <= 16'h1111;
                    2'd1: wr_data <= 16'h2222;
                    2'd2: wr_data <= 16'h3333;
                    2'd3: wr_data <= 16'h4444;
                endcase

                state <= ST_WRITE_WAIT;
            end

            ST_WRITE_WAIT: begin
                wr_enable <= 1'b0;
                if (!busy) begin
                    if (index == 2'd3) begin
                        state <= ST_READ_REQ;   // only now read
                        index <= 0;
                    end else begin
                        index <= index + 1;
                        state <= ST_WRITE;
                    end
                end
            end

            /* -------- SINGLE READ (addr 0) -------- */
            ST_READ_REQ: begin
                rd_addr   <= 24'd0;     // ONLY address 0
                rd_enable <= 1'b1;
					 state <= ST_READ_WAIT;
            end
 
            ST_READ_WAIT: begin
                if (rd_ready) begin
						  rd_enable <= 1'b0;
                    display_value <= rd_data;
                    state <= ST_DONE;
                end
            end

            ST_DONE: begin
                state <= ST_DONE; // stay forever
            end

            endcase
        end
    end


endmodule
