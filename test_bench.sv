`timescale 1ns/1ps

module sdram_7seg_tb;

    /* ---------------- CLOCK / RESET ---------------- */
    reg clk;
    reg rst_n;

    initial clk = 0;
    always #5 clk = ~clk;   // 100 MHz

    /* ---------------- HOST INTERFACE ---------------- */
    reg  [23:0] wr_addr;
    reg  [15:0] wr_data;
    reg         wr_enable;

    reg  [23:0] rd_addr;
    reg         rd_enable;
    wire [15:0] rd_data;
    wire        rd_ready;
    wire        busy;
    wire [4:0]  dbg_state;

    /* ---------------- SDRAM INTERFACE ---------------- */
    wire [12:0] addr;
    wire [1:0]  bank_addr;
    wire [15:0] data;
    wire        clock_enable;
    wire        cs_n, ras_n, cas_n, we_n;
    wire        data_mask_low, data_mask_high;

    /* ---------------- SDRAM DATA BUS MODEL ---------------- */
    reg [15:0] data_r;
    assign data = data_r;

    /* ---------------- DISPLAY ---------------- */
    reg [6:0]  HEX0;
    reg [6:0]  HEX1;
    reg [6:0]  HEX2;
    reg [6:0]  HEX3;
    reg  [15:0] display_value;

    /* ---------------- DUT ---------------- */
    sdram_controller dut (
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
        .ras_n(cs_n),
        .cas_n(cas_n),
        .we_n(we_n),
        .data_mask_low(data_mask_low),
        .data_mask_high(data_mask_high)
    );

    /* ---------------- 7-SEG DRIVER ---------------- */
    show_16bit_hex u_7seg (
        .value(display_value),
        .HEX0(HEX0),
        .HEX1(HEX1),
        .HEX2(HEX2),
        .HEX3(HEX3)
    );

    /* ---------------- SDRAM READ DATA MODEL ---------------- */
    always @(posedge clk) begin
        if (dbg_state == 5'b10100)   // READ_READ
            data_r <= 16'h1111;      // value stored at address 0
        else
            data_r <= 16'hzzzz;
    end

    /* ---------------- DISPLAY CAPTURE ---------------- */
    always @(posedge clk) begin
        if (rd_ready) begin
            display_value <= rd_data;
            $display("[%0t] DISPLAY VALUE = %h", $time, rd_data);
        end
    end

    /* ---------------- TEST SEQUENCE ---------------- */
    initial begin
        /* Defaults */
        rst_n     = 0;
        wr_enable = 0;
        rd_enable = 0;
        wr_addr   = 0;
        rd_addr   = 0;
        wr_data   = 0;
        data_r    = 16'hzzzz;
        display_value = 16'h0000;

        /* Reset */
        repeat (5) @(posedge clk);
        rst_n = 1;
        $display("[%0t] Reset released", $time);

        /* Wait for init */
        wait (dut.state == dut.IDLE);
        $display("[%0t] SDRAM init complete", $time);

        /* Write all data */
        write_word(24'd0, 16'h1111);
        write_word(24'd2, 16'h2222);
        write_word(24'd4, 16'h3333);
        write_word(24'd6, 16'h4444);

        $display("[%0t] ALL WRITES DONE", $time);

        /* Read only address 0 */
        read_word(24'd0);

        #200;
        $finish;
    end

    /* ---------------- WRITE TASK ---------------- */
    task write_word(input [23:0] addr_i, input [15:0] data_i);
    begin
        @(posedge clk);
        wr_addr   <= addr_i;
        wr_data   <= data_i;
        wr_enable <= 1'b1;

        wait (dbg_state == 5'b11000); // WRIT_ACT
        @(posedge clk);
        wr_enable <= 1'b0;

        wait (!busy);
        $display("[%0t] WRITE addr=%h data=%h", $time, addr_i, data_i);
    end
    endtask

    /* ---------------- READ TASK ---------------- */
    task read_word(input [23:0] addr_i);
    begin
        @(posedge clk);
        rd_addr   <= addr_i;
        rd_enable <= 1'b1;

        wait (dbg_state == 5'b10000); // READ_ACT
        @(posedge clk);
        rd_enable <= 1'b0;

        wait (rd_ready);
        $display("[%0t] READ addr=%h data=%h", $time, addr_i, rd_data);
    end
    endtask

endmodule

