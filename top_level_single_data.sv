// Top-level design that writes data to SDRAM and reads it back
// Includes multiple implementation examples
//
// IMPORTANT: All designs wait for SDRAM initialization to complete before
// issuing read/write commands. The controller's internal 'refresh_en' signal
// goes high after the initialization sequence completes (~100us). This is
// accessed via hierarchical reference: sdram_ctrl.refresh_en
//
// Initialization Sequence (handled automatically by controller):
//   1. Power-on wait (100us / 10000 clock cycles at 100MHz)
//   2. Precharge all banks
//   3. Two auto-refresh cycles
//   4. Mode register set
//   5. refresh_en goes high -> Ready for operation

//=============================================================================
// Example 1: Simple Sequential Write/Read Pattern
// Writes a pattern to memory, then reads it back for verification
//=============================================================================
module top_level (
    input  wire        clk,           // 100MHz system clock
    input  wire        rst_n,         // Active-low reset
    input  wire        start,         // Start write/read sequence
    output wire        done,          // Sequence complete
    output wire        error,         // Mismatch detected

    /* Seven segment displays */
    output wire [6:0]  HEX0,
    output wire [6:0]  HEX1,
    output wire [6:0]  HEX2,
    output wire [6:0]  HEX3,
    
    // SDRAM Interface
    output wire [12:0] addr,
    output wire [1:0]  bank_addr,
    inout  wire  [15:0] data,
    output wire        clock_enable,
    output wire        cs_n,
    output wire        ras_n,
    output wire        cas_n,
    output wire        we_n,
    output wire        data_mask_low,
    output wire        data_mask_high,
    output wire [3:0]       ledr,
    output wire [2:0]       ledg
);

    // State machine
    typedef enum logic [3:0] {
        POWER_ON,
        WAIT_INIT,
        IDLE,
        WRITE_DATA,
        WAIT_WRITE,
        READ_DATA,
        WAIT_READ,
        VERIFY,
        COMPLETE,
        ERROR_STATE
    } state_t;
    
    state_t state, next_state;
    
    // Controller interface signals
    logic        ctrl_initial;
    logic        ctrl_rst;
    logic        ctrl_rw;
    logic [22:0] ctrl_addr;
    logic [1:0]  ctrl_ba;
    logic [15:0] ctrl_data_in;
    logic [15:0] ctrl_data_out;
    logic        ctrl_busy;
    logic        ctrl_reconfig;
    logic        ctrl_init_done;  // Signals SDRAM init complete
    
    // Test pattern generation
    logic [7:0]  test_counter;      // Write 256 words
    logic [15:0] expected_data;
    logic [15:0] test_pattern;
    logic [15:0] display_value;
    
    // Generate test pattern: incremental with base offset
    assign test_pattern = 16'h1111;
    
    // SDRAM Controller instance
    SDRAM_controller #(
        .A_WIDTH(13),
        .BA_WIDTH(2),
        .D_WIDTH(16),
        .A_ROW_WIDTH(13),
        .A_COL_WIDTH(10)
    ) sdram_ctrl (
        .i_rst(ctrl_rst),
        .i_clk(clk),
        .i_reconfig(ctrl_reconfig),
        .i_initial(ctrl_initial),
        .i_addr(ctrl_addr),
        .i_ba(ctrl_ba),
        .i_data(ctrl_data_in),
        .i_rw(ctrl_rw),
        .i_mode_register(13'b0001000100000),  // Latency=2, burst=1
        .A(addr),
        .BA(bank_addr),
        .DQ(data),
        .CKE(clock_enable),
        .CS_N(cs_n),
        .RAS_N(ras_n),
        .CAS_N(cas_n),
        .WE_N(we_n),
        .DQML(data_mask_low),
        .DQMH(data_mask_high),
        .o_data(ctrl_data_out),
        .o_busy(ctrl_busy),
        .refresh_en(ctrl_init_done)  // Expose init done signal
    );
    
    // Monitor SDRAM initialization completion
    // The controller's refresh_en signal goes high after initialization
    assign ledg[0] = ctrl_init_done;  // Indicate init done on LEDG[0]
    assign ledg[1] = ctrl_busy;
    
    // State register
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            state <= POWER_ON;
        else
            state <= next_state;
    end
    
    // Next state logic
    always_comb begin
        next_state = state;
        
        case (state)
            POWER_ON:
                next_state = WAIT_INIT;
                
            WAIT_INIT:
                if (ctrl_init_done)  // Wait for SDRAM initialization to complete
                    next_state = IDLE;
                    
            IDLE: 
                if (start)
                    next_state = WRITE_DATA;
                    
            WRITE_DATA:
                next_state = WAIT_WRITE;
                
            WAIT_WRITE:
                if (!ctrl_busy) begin
                    if (test_counter == 8'd255)
                        next_state = READ_DATA;
                    else
                        next_state = WAIT_WRITE;
                end
                
            READ_DATA:
                next_state = WAIT_READ;
                
            WAIT_READ:
                if (!ctrl_busy) begin
                    if (test_counter == 8'd3)
                        next_state = VERIFY;
                    else
                        next_state = WAIT_READ;
                end
                    
                    
            VERIFY:
                if (ctrl_data_out != expected_data)
                    next_state = ERROR_STATE;
                else
                    next_state = COMPLETE;
                    
            COMPLETE:
                next_state = COMPLETE;
                
            ERROR_STATE:
                next_state = ERROR_STATE;  // Stay in error
                
            default:
                next_state = IDLE;
        endcase
    end
    
    // Output logic and control signals
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            ctrl_initial <= 1'b0;
            ctrl_rst <= 1'b0;
            ctrl_rw <= 1'b0;
            ctrl_addr <= 23'd0;
            ctrl_ba <= 2'b00;
            ctrl_data_in <= 16'd0;
            ctrl_reconfig <= 1'b0;
            test_counter <= 8'd0;
            expected_data <= 16'd0;
            done <= 1'b0;
            error <= 1'b0;
        end else begin
            // Default values
            ctrl_initial <= 1'b0;
            ctrl_reconfig <= 1'b0;
            done <= 1'b0;
            
            case (state)
                POWER_ON: begin
                    ctrl_rst <= 1'b1;
                    // Do nothing, just wait one cycle
                end
                
                WAIT_INIT: begin
                    // Wait for SDRAM initialization to complete
                    // The refresh_en signal will go high when ready
                end
                
                IDLE: begin
                    test_counter <= 8'd0;
                    error <= 1'b0;
                end
                
                WRITE_DATA: begin
                    ctrl_initial <= 1'b1;
                    ctrl_rw <= 1'b1;
                    ctrl_addr <= 23'd0;  // Sequential addresses
                    ctrl_ba <= 2'b00;  // Bank 0
                    ctrl_data_in <= test_pattern;
                end
                
                WAIT_WRITE: begin
                    if (!ctrl_busy)
                        test_counter <= test_counter + 8'd1;
                end
                
                READ_DATA: begin
                    test_counter <= 8'd0;  // Reset for read
                    ctrl_initial <= 1'b1;
                    ctrl_rw <= 1'b0;
                    ctrl_addr <= 23'd0;  // Same addresses
                    ctrl_ba <= 2'b00;
                    expected_data <= test_pattern;
                end
                
                WAIT_READ: begin
                    if (!ctrl_busy)
                        test_counter <= test_counter + 8'd1;
                end
                
                VERIFY: begin
                    if (ctrl_data_out != expected_data)
                        error <= 1'b1;
                end
                
                COMPLETE: begin
                    done <= 1'b1;
                end
                
                ERROR_STATE: begin
                    error <= 1'b1;
                end
            endcase
        end
    end

    always_comb begin
        case (state)
            POWER_ON:     ledr = 4'b0001;
            WAIT_INIT:    ledr = 4'b0010;
            WRITE_DATA:   ledr = 4'b0100;
            WAIT_WRITE:   ledr = 4'b1000;
            READ_DATA:    ledr = 4'b0011;
            WAIT_READ:    ledr = 4'b0101;
            VERIFY:       ledr = 4'b1001;
            COMPLETE:     ledr = 4'b0111;
            ERROR_STATE:  ledr = 4'b1111;
            IDLE:         ledr = 4'b1010;
            default:      ledr = 4'b0000;
        endcase
    end

    assign display_value = ctrl_data_out;  // Display test counter on HEX

        /* Seven segment display */
    show_16bit_hex u_display (
        .value(display_value),
        .HEX0(HEX0),
        .HEX1(HEX1),
        .HEX2(HEX2),
        .HEX3(HEX3)
    );

endmodule