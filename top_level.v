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

    /* Test data */
    localparam NUM_WORDS = 4;
    reg [15:0] test_data [0:NUM_WORDS-1];

    initial begin
        test_data[0] = 16'h1111;
        test_data[1] = 16'h2222;
        test_data[2] = 16'h3333;
        test_data[3] = 16'h4444;
    end

    /* Hold time (~2 seconds @ 100 MHz) */
    localparam integer HOLD_TIME = 200_000_000;
    reg [31:0] hold_cnt;

    /* FSM states (pure Verilog) */
    localparam ST_INIT       = 3'd0;
    localparam ST_WRITE      = 3'd1;
    localparam ST_WRITE_WAIT = 3'd2;
    localparam ST_READ_REQ   = 3'd3;
    localparam ST_READ_WAIT  = 3'd4;
    localparam ST_HOLD       = 3'd5;

    reg [2:0] state;
    reg [2:0] index;

    /* FSM logic */
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state         <= ST_INIT;
            index         <= 0;
            wr_enable     <= 0;
            rd_enable     <= 0;
            wr_addr       <= 0;
            rd_addr       <= 0;
            wr_data       <= 0;
            display_value <= 16'h0000;
            hold_cnt      <= 0;
        end else begin
            wr_enable <= 0;
            rd_enable <= 0;

            case (state)

            /* Wait until SDRAM init completes */
            ST_INIT:
                if (!busy)
                    state <= ST_WRITE;

            /* Issue WRITE */
            ST_WRITE: begin
                wr_addr   <= index * 2;
                wr_data   <= test_data[index];
                wr_enable <= 1'b1;
                state     <= ST_WRITE_WAIT;
            end

            /* Wait for write to finish */
            ST_WRITE_WAIT:
                if (!busy) begin
                    if (index == NUM_WORDS-1) begin
                        index <= 0;
                        state <= ST_READ_REQ;
                    end else begin
                        index <= index + 1;
                        state <= ST_WRITE;
                    end
                end

            /* Issue READ request and hold rd_enable until READ_ACT */
            ST_READ_REQ: begin
                rd_addr   <= index * 2;
                rd_enable <= 1'b1;

                if (u_sdram.state == u_sdram.READ_ACT) begin
                    rd_enable <= 1'b0;   // controller has latched the address
                    state     <= ST_READ_WAIT;
                end
            end

            /* Wait for rd_ready and latch data */
            ST_READ_WAIT:
                if (rd_ready) begin
                    display_value <= rd_data;
                    hold_cnt      <= 0;
                    state         <= ST_HOLD;
                end

            /* Hold value on display */
            ST_HOLD:
                if (hold_cnt == HOLD_TIME) begin
                    if (index == NUM_WORDS-1) begin
                        // Stop here, hold last value forever
                        state <= ST_HOLD;
                    end else begin
                        index <= index + 1;
                        state <= ST_READ_REQ;
                    end
                end else
                    hold_cnt <= hold_cnt + 1;

            default:
                state <= ST_INIT;
            endcase
        end
    end

endmodule
