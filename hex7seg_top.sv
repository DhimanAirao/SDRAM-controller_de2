module show_16bit_hex (
    input  [15:0] value,
    output [6:0] HEX0,
    output [6:0] HEX1,
    output [6:0] HEX2,
    output [6:0] HEX3
);

    hex7seg h0 (.hex(value[3:0]),   .seg(HEX0));  // Least significant nibble
    hex7seg h1 (.hex(value[7:4]),   .seg(HEX1));
    hex7seg h2 (.hex(value[11:8]),  .seg(HEX2));
    hex7seg h3 (.hex(value[15:12]), .seg(HEX3));  // Most significant nibble

endmodule
