// ============================================================
// 8-bit ALU — core arithmetic/logic unit for a RISC-V-inspired
// simple processor datapath.
//
// Supports the operations a real CPU's ALU needs to execute
// R-type instructions and branch comparisons:
//   ADD, SUB, AND, OR, XOR, NOT, SLL, SRL, SLT
//
// Also produces the 4 classic status flags used for conditional
// branches (BEQ, BNE, BLT, etc. all depend on these):
//   Zero      - result == 0
//   Carry     - unsigned overflow out of the MSB (ADD) / borrow (SUB)
//   Overflow  - SIGNED overflow (result flipped sign incorrectly)
//   Negative  - MSB of result (sign bit, for signed numbers)
// ============================================================

`timescale 1ns/1ps

module alu #(parameter WIDTH = 8) (
    input  [WIDTH-1:0] a,
    input  [WIDTH-1:0] b,
    input  [3:0]       opcode,

    output reg [WIDTH-1:0] result,
    output reg             zero,
    output reg             carry,
    output reg             overflow,
    output reg             negative
);

    localparam SHAMT_WIDTH = $clog2(WIDTH);

    // Opcode definitions (4 bits = up to 16 operations, we use 9)
    localparam ADD    = 4'b0000;
    localparam SUB    = 4'b0001;
    localparam AND_OP = 4'b0010;
    localparam OR_OP  = 4'b0011;
    localparam XOR_OP = 4'b0100;
    localparam NOT_OP = 4'b0101;
    localparam SLL    = 4'b0110;  // shift left logical
    localparam SRL    = 4'b0111;  // shift right logical
    localparam SLT    = 4'b1000;  // set-less-than (signed)

    // One extra bit of width lets us catch the carry/borrow bit
    // that falls "off the edge" of a normal 8-bit add/subtract.
    reg [WIDTH:0] wide_result;

    always @(*) begin
        // Defaults — most ops don't use carry/overflow, so we
        // clear them each time to avoid holding a stale value.
        carry       = 1'b0;
        overflow    = 1'b0;
        wide_result = {(WIDTH+1){1'b0}};

        case (opcode)
            ADD: begin
                wide_result = {1'b0, a} + {1'b0, b};
                result      = wide_result[WIDTH-1:0];
                carry       = wide_result[WIDTH];
                // Signed overflow rule for addition:
                // overflow happens only when BOTH operands have the
                // same sign, but the result's sign doesn't match.
                overflow    = (a[WIDTH-1] == b[WIDTH-1]) &&
                              (result[WIDTH-1] != a[WIDTH-1]);
            end

            SUB: begin
                wide_result = {1'b0, a} - {1'b0, b};
                result      = wide_result[WIDTH-1:0];
                carry       = wide_result[WIDTH]; // acts as a "borrow" flag here
                // Signed overflow rule for subtraction:
                // overflow happens only when operands have DIFFERENT
                // signs, but the result's sign doesn't match a's sign.
                overflow    = (a[WIDTH-1] != b[WIDTH-1]) &&
                              (result[WIDTH-1] != a[WIDTH-1]);
            end

            AND_OP: result = a & b;
            OR_OP:  result = a | b;
            XOR_OP: result = a ^ b;
            NOT_OP: result = ~a;

            SLL: result = a << b[SHAMT_WIDTH-1:0]; // shift amount = lower log2(WIDTH) bits of b
            SRL: result = a >> b[SHAMT_WIDTH-1:0];

            SLT: result = ($signed(a) < $signed(b))
                            ? {{(WIDTH-1){1'b0}}, 1'b1}
                            : {WIDTH{1'b0}};

            default: result = {WIDTH{1'b0}};
        endcase

        zero     = (result == {WIDTH{1'b0}});
        negative = result[WIDTH-1];
    end

endmodule
