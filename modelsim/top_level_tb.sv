`timescale 1ns/1ps

module tb_top_level;

    //============================================================
    // Clock & Reset
    //============================================================
    reg clk;
    reg rst_n;
    reg start;

    wire done;
    wire error;

    //============================================================
    // Seven segment (ignored in TB)
    //============================================================
    wire [6:0] HEX0, HEX1, HEX2, HEX3;

    //============================================================
    // SDRAM interface
    //============================================================

    wire [3:0] ledr;
    wire [2:0] ledg;

    logic [12:0] A;                             //SDRAM address bus
    logic [1:0] BA;                           //Banks select address
    logic CKE;                                         //Clock enable
    logic CS_N;                                        //Chip select
    logic RAS_N;                                       //Row address strobe command
    logic CAS_N;                                       //Column address strobe command
    logic WE_N;                                        //Write enable
    logic DQML;                                        //Lower byte, input/output mask
    logic DQMH;                                        //Upper byte, input/ouptut mask

    //Fix hold violations - there is a hold time requirement of 800ps so I have added this delay manually
    logic [12:0] A_tmp;                         //SDRAM address bus
    logic [1:0] BA_tmp;                       //Banks select address
    logic CLK_tmp;                                     //SDRAM clock input - 100MHz.
    logic CKE_tmp;                                     //Clock enable
    logic CS_N_tmp;                                    //Chip select
    logic RAS_N_tmp;                                   //Row address strobe command
    logic CAS_N_tmp;                                   //Column address strobe command
    logic WE_N_tmp;                                    //Write enable
    logic DQM_tmpL;                                    //Lower byte, input/output mask
    logic DQMH_tmp;                                    //Upper byte, input/ouptut mask

    tri [15:0] DQ;                              //DQ bus is of type 'tri' since both the controller and the SDRAM might output high-z value



    //============================================================
    // 100 MHz clock
    //============================================================
    initial clk = 0;
    always #5 clk = ~clk;   // 100 MHz

    //============================================================
    // SDRAM Model (IS42S16320 / MT48LC16M16 compatible)
    //============================================================
    //SDRAM IC instantiation
    IS42S16320 m1(.Dq(DQ),
                .Addr(A),
                .Ba(BA),
                .Clk(clk),
                .Cke(CKE), 
                .Cs_n(CS_N),
                .Ras_n(RAS_N),
                .Cas_n(CAS_N),
                .We_n(WE_N),
                .Dqm({DQMH,DQML})
            );

    //============================================================
    // DUT
    //============================================================
    top_level dut (
        .clk(clk),
        .rst_n(rst_n),
        .start(start),
        .done(done),
        .error(error),

        .HEX0(HEX0),
        .HEX1(HEX1),
        .HEX2(HEX2),
        .HEX3(HEX3),

        .addr(A_tmp),
        .bank_addr(BA_tmp),
        .data(DQ),
        .clock_enable(CKE_tmp),
        .cs_n(CS_N_tmp),
        .ras_n(RAS_N_tmp),
        .cas_n(CAS_N_tmp),
        .we_n(WE_N_tmp),
        .data_mask_low(DQML_tmp),
        .data_mask_high(DQMH_tmp)
    );

//Hold violations fix by adding delay of 900ps
// Fix hold violations safely
assign #1.2 A     = A_tmp;
assign #1.2 BA    = BA_tmp;
assign #1.2 CKE   = CKE_tmp;
assign #1.2 CS_N  = CS_N_tmp;
assign #1.2 RAS_N = RAS_N_tmp;
assign #1.2 CAS_N = CAS_N_tmp;
assign #1.2 WE_N  = WE_N_tmp;
assign #1.2 DQMH  = DQMH_tmp;
assign #1.2 DQML  = DQML_tmp;

    //============================================================
    // Test sequence
    //============================================================
    initial begin
        $display("==== SDRAM TOP LEVEL TEST START ====");

        rst_n = 0;
        start = 0;

        // Reset hold
        repeat (10) @(posedge clk);
        rst_n = 1;

        // --------------------------------------------------------
        // WAIT FOR SDRAM INIT (~100us)
        // --------------------------------------------------------
        wait (dut.ctrl_init_done == 1'b1);
        $display("[%0t] SDRAM Initialization Done", $time);

        // --------------------------------------------------------
        // Start transaction
        // --------------------------------------------------------
        @(posedge clk);
        start = 1;

        $display("[%0t] Start asserted", $time);

        // --------------------------------------------------------
        // Wait for completion
        // --------------------------------------------------------
        wait (done || error);

        if (done && !error) begin
            $display("[%0t] TEST PASSED ✔", $time);
        end
        else begin
            $display("[%0t] TEST FAILED ✘", $time);
        end

        // Let signals settle
        repeat (20) @(posedge clk);
        $stop;
    end

    //============================================================
    // Monitor
    //============================================================
    always @(posedge clk) begin
        $display("[%0t] STATE=%0d  BUSY=%b  ADDR=%0d  DATA_OUT=%h",
                 $time,
                 dut.state,
                 dut.ctrl_busy,
                 dut.ctrl_addr,
                 dut.ctrl_data_out);
    end

    //============================================================
    // Waveform dump
    //============================================================
    initial begin
        $dumpfile("top_level.vcd");
        $dumpvars(0, tb_top_level);
    end

endmodule
