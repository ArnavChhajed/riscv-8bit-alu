// ============================================================
// Self-checking testbench for the 8-bit RISC-V-inspired ALU.
//
// Validates all 9 opcodes + unmapped default opcodes and all
// 4 status flags (Zero, Carry, Overflow, Negative) against a
// golden reference model:
//   1. Directed tests covering every opcode and signed vs.
//      unsigned overflow/borrow corner cases (dumped to VCD).
//   2. Exhaustive boundary-pair sweep across all 16 opcodes.
//   3. Deterministic pseudo-random regression sweep.
// ============================================================

`timescale 1ns/1ps

module alu_tb;

    localparam WIDTH = 8;

    localparam ADD    = 4'b0000;
    localparam SUB    = 4'b0001;
    localparam AND_OP = 4'b0010;
    localparam OR_OP  = 4'b0011;
    localparam XOR_OP = 4'b0100;
    localparam NOT_OP = 4'b0101;
    localparam SLL    = 4'b0110;
    localparam SRL    = 4'b0111;
    localparam SLT    = 4'b1000;

    reg  [WIDTH-1:0] a, b;
    reg  [3:0]       opcode;
    wire [WIDTH-1:0] result;
    wire             zero, carry, overflow, negative;

    integer pass_count;
    integer fail_count;
    integer i, j, op;
    reg [31:0] prng_seed;

    // Boundary values covering 0, small +/-, signed/unsigned extremes
    reg [WIDTH-1:0] boundary_vals [0:7];

    // Device under test
    alu #(.WIDTH(WIDTH)) dut (
        .a(a),
        .b(b),
        .opcode(opcode),
        .result(result),
        .zero(zero),
        .carry(carry),
        .overflow(overflow),
        .negative(negative)
    );

    // Golden reference model computing expected result and flags
    task compute_expected(
        input  [WIDTH-1:0] ta,
        input  [WIDTH-1:0] tb,
        input  [3:0]       top,
        output [WIDTH-1:0] exp_res,
        output             exp_z,
        output             exp_c,
        output             exp_v,
        output             exp_n
    );
        reg [WIDTH:0] wide;
        begin
            exp_c = 1'b0;
            exp_v = 1'b0;
            wide  = {(WIDTH+1){1'b0}};

            case (top)
                ADD: begin
                    wide    = {1'b0, ta} + {1'b0, tb};
                    exp_res = wide[WIDTH-1:0];
                    exp_c   = wide[WIDTH];
                    exp_v   = (ta[WIDTH-1] == tb[WIDTH-1]) &&
                              (exp_res[WIDTH-1] != ta[WIDTH-1]);
                end
                SUB: begin
                    wide    = {1'b0, ta} - {1'b0, tb};
                    exp_res = wide[WIDTH-1:0];
                    exp_c   = wide[WIDTH];
                    exp_v   = (ta[WIDTH-1] != tb[WIDTH-1]) &&
                              (exp_res[WIDTH-1] != ta[WIDTH-1]);
                end
                AND_OP:  exp_res = ta & tb;
                OR_OP:   exp_res = ta | tb;
                XOR_OP:  exp_res = ta ^ tb;
                NOT_OP:  exp_res = ~ta;
                SLL:     exp_res = ta << tb[2:0];
                SRL:     exp_res = ta >> tb[2:0];
                SLT:     exp_res = ($signed(ta) < $signed(tb)) ? 8'd1 : 8'd0;
                default: exp_res = 8'd0;
            endcase

            exp_z = (exp_res == 8'd0);
            exp_n = exp_res[WIDTH-1];
        end
    endtask

    // Directed test task with explicit expected result and flags
    task check_directed(
        input [WIDTH-1:0] ta,
        input [WIDTH-1:0] tb,
        input [3:0]       top,
        input [WIDTH-1:0] exp_res,
        input             exp_z,
        input             exp_c,
        input             exp_v,
        input             exp_n,
        input [8*28-1:0]  label
    );
        begin
            a = ta;
            b = tb;
            opcode = top;
            #10;

            if (result   !== exp_res ||
                zero     !== exp_z   ||
                carry    !== exp_c   ||
                overflow !== exp_v   ||
                negative !== exp_n) begin
                fail_count = fail_count + 1;
                $display("FAIL | %s | op=%b a=0x%02h b=0x%02h | got res=0x%02h (Z=%b C=%b V=%b N=%b) | exp res=0x%02h (Z=%b C=%b V=%b N=%b)",
                         label, top, ta, tb,
                         result, zero, carry, overflow, negative,
                         exp_res, exp_z, exp_c, exp_v, exp_n);
            end else begin
                pass_count = pass_count + 1;
                $display("PASS | %s | op=%b a=%3d (0x%02h) b=%3d (0x%02h) -> res=%3d (0x%02h) [Z=%b C=%b V=%b N=%b]",
                         label, top, ta, ta, tb, tb, result, result, zero, carry, overflow, negative);
            end
        end
    endtask

    // Reference-model check task (quiet on pass, verbose on fail)
    task check_against_ref(
        input [WIDTH-1:0] ta,
        input [WIDTH-1:0] tb,
        input [3:0]       top
    );
        reg [WIDTH-1:0] exp_res;
        reg             exp_z, exp_c, exp_v, exp_n;
        begin
            compute_expected(ta, tb, top, exp_res, exp_z, exp_c, exp_v, exp_n);
            a = ta;
            b = tb;
            opcode = top;
            #1;

            if (result   !== exp_res ||
                zero     !== exp_z   ||
                carry    !== exp_c   ||
                overflow !== exp_v   ||
                negative !== exp_n) begin
                fail_count = fail_count + 1;
                $display("FAIL (ref) | op=%b a=0x%02h b=0x%02h | got res=0x%02h (Z=%b C=%b V=%b N=%b) | exp res=0x%02h (Z=%b C=%b V=%b N=%b)",
                         top, ta, tb,
                         result, zero, carry, overflow, negative,
                         exp_res, exp_z, exp_c, exp_v, exp_n);
            end else begin
                pass_count = pass_count + 1;
            end
        end
    endtask

    initial begin
        pass_count = 0;
        fail_count = 0;
        prng_seed  = 32'h1234_5678;

        $dumpfile("alu_waveform.vcd");
        $dumpvars(0, alu_tb);

        $display("==========================================================================================");
        $display(" 8-bit RISC-V-Inspired ALU Self-Checking Testbench");
        $display("==========================================================================================");

        // --- ADD: normal, zero, unsigned carry only, signed overflow only, both ---
        check_directed(8'd15,  8'd10,  ADD, 8'd25,  1'b0, 1'b0, 1'b0, 1'b0, "ADD normal (15+10)          ");
        check_directed(8'd0,   8'd0,   ADD, 8'd0,   1'b1, 1'b0, 1'b0, 1'b0, "ADD zero (0+0)              ");
        check_directed(8'd200, 8'd100, ADD, 8'd44,  1'b0, 1'b1, 1'b0, 1'b0, "ADD unsigned carry only     ");
        check_directed(8'd127, 8'd1,   ADD, 8'd128, 1'b0, 1'b0, 1'b1, 1'b1, "ADD signed overflow (+127+1)");
        check_directed(8'd128, 8'd128, ADD, 8'd0,   1'b1, 1'b1, 1'b1, 1'b0, "ADD carry + signed overflow ");
        check_directed(8'd255, 8'd1,   ADD, 8'd0,   1'b1, 1'b1, 1'b0, 1'b0, "ADD wrap to zero (-1+1)     ");
        check_directed(8'd255, 8'd255, ADD, 8'd254, 1'b0, 1'b1, 1'b0, 1'b1, "ADD (-1)+(-1) = -2          ");

        // --- SUB: normal, zero, unsigned borrow only, signed overflow only, both ---
        check_directed(8'd15,  8'd10,  SUB, 8'd5,   1'b0, 1'b0, 1'b0, 1'b0, "SUB normal (15-10)          ");
        check_directed(8'd42,  8'd42,  SUB, 8'd0,   1'b1, 1'b0, 1'b0, 1'b0, "SUB zero (42-42)            ");
        check_directed(8'd10,  8'd15,  SUB, 8'd251, 1'b0, 1'b1, 1'b0, 1'b1, "SUB borrow only (10-15)     ");
        check_directed(8'd128, 8'd1,   SUB, 8'd127, 1'b0, 1'b0, 1'b1, 1'b0, "SUB signed overflow (-128-1)");
        check_directed(8'd127, 8'd255, SUB, 8'd128, 1'b0, 1'b1, 1'b1, 1'b1, "SUB borrow + signed ovf     ");
        check_directed(8'd0,   8'd1,   SUB, 8'd255, 1'b0, 1'b1, 1'b0, 1'b1, "SUB 0-1 = -1 (0xFF)         ");

        // --- Logic operations: AND, OR, XOR, NOT ---
        check_directed(8'h0C,  8'h0A,  AND_OP, 8'h08, 1'b0, 1'b0, 1'b0, 1'b0, "AND (0x0C & 0x0A)           ");
        check_directed(8'hAA,  8'h55,  AND_OP, 8'h00, 1'b1, 1'b0, 1'b0, 1'b0, "AND disjoint -> zero        ");
        check_directed(8'h0C,  8'h0A,  OR_OP,  8'h0E, 1'b0, 1'b0, 1'b0, 1'b0, "OR  (0x0C | 0x0A)           ");
        check_directed(8'hAA,  8'h55,  OR_OP,  8'hFF, 1'b0, 1'b0, 1'b0, 1'b1, "OR  complements -> 0xFF     ");
        check_directed(8'h0C,  8'h0A,  XOR_OP, 8'h06, 1'b0, 1'b0, 1'b0, 1'b0, "XOR (0x0C ^ 0x0A)           ");
        check_directed(8'hA5,  8'hA5,  XOR_OP, 8'h00, 1'b1, 1'b0, 1'b0, 1'b0, "XOR self -> zero            ");
        check_directed(8'h0C,  8'h00,  NOT_OP, 8'hF3, 1'b0, 1'b0, 1'b0, 1'b1, "NOT (~0x0C)                 ");
        check_directed(8'hFF,  8'h00,  NOT_OP, 8'h00, 1'b1, 1'b0, 1'b0, 1'b0, "NOT (~0xFF) -> zero         ");

        // --- Shift operations: SLL, SRL ---
        check_directed(8'd1,   8'd3,   SLL, 8'd8,   1'b0, 1'b0, 1'b0, 1'b0, "SLL (1 << 3)                ");
        check_directed(8'd1,   8'd7,   SLL, 8'h80,  1'b0, 1'b0, 1'b0, 1'b1, "SLL into sign bit (1 << 7)  ");
        check_directed(8'd1,   8'd11,  SLL, 8'd8,   1'b0, 1'b0, 1'b0, 1'b0, "SLL masks shamt to b[2:0]   ");
        check_directed(8'h80,  8'd1,   SLL, 8'h00,  1'b1, 1'b0, 1'b0, 1'b0, "SLL shifts MSB out -> zero  ");
        check_directed(8'd16,  8'd2,   SRL, 8'd4,   1'b0, 1'b0, 1'b0, 1'b0, "SRL (16 >> 2)               ");
        check_directed(8'h80,  8'd7,   SRL, 8'd1,   1'b0, 1'b0, 1'b0, 1'b0, "SRL logical (0x80 >> 7 = 1) ");
        check_directed(8'h01,  8'd1,   SRL, 8'h00,  1'b1, 1'b0, 1'b0, 1'b0, "SRL shifts LSB out -> zero  ");

        // --- Set-Less-Than (signed): SLT ---
        check_directed(8'd5,   8'd10,  SLT, 8'd1,   1'b0, 1'b0, 1'b0, 1'b0, "SLT pos < pos (5 < 10)      ");
        check_directed(8'd10,  8'd5,   SLT, 8'd0,   1'b1, 1'b0, 1'b0, 1'b0, "SLT pos > pos (10 < 5)      ");
        check_directed(8'd5,   8'd5,   SLT, 8'd0,   1'b1, 1'b0, 1'b0, 1'b0, "SLT equal (5 < 5)           ");
        check_directed(8'hFB,  8'd5,   SLT, 8'd1,   1'b0, 1'b0, 1'b0, 1'b0, "SLT neg < pos (-5 < 5)      ");
        check_directed(8'd5,   8'hFB,  SLT, 8'd0,   1'b1, 1'b0, 1'b0, 1'b0, "SLT pos < neg (5 < -5)      ");
        check_directed(8'h80,  8'h7F,  SLT, 8'd1,   1'b0, 1'b0, 1'b0, 1'b0, "SLT min < max (-128 < 127)  ");
        check_directed(8'h7F,  8'h80,  SLT, 8'd0,   1'b1, 1'b0, 1'b0, 1'b0, "SLT max < min (127 < -128)  ");

        // --- Unmapped / default opcodes ---
        check_directed(8'hAA,  8'h55,  4'b1001, 8'd0, 1'b1, 1'b0, 1'b0, 1'b0, "DEFAULT opcode 4'b1001      ");
        check_directed(8'hFF,  8'hFF,  4'b1111, 8'd0, 1'b1, 1'b0, 1'b0, 1'b0, "DEFAULT opcode 4'b1111      ");

        // Keep alu_waveform.vcd clean and focused on directed opcode-path analysis
        #10;
        $dumpoff;

        // --- Exhaustive boundary-pair sweep across all 16 opcodes (8 * 8 * 16 = 1024 tests) ---
        boundary_vals[0] = 8'h00; // 0
        boundary_vals[1] = 8'h01; // +1
        boundary_vals[2] = 8'h07; // max shift
        boundary_vals[3] = 8'h7E; // +126
        boundary_vals[4] = 8'h7F; // +127 (INT8_MAX)
        boundary_vals[5] = 8'h80; // -128 (INT8_MIN)
        boundary_vals[6] = 8'h81; // -127
        boundary_vals[7] = 8'hFF; // -1 / UINT8_MAX

        for (op = 0; op < 16; op = op + 1) begin
            for (i = 0; i < 8; i = i + 1) begin
                for (j = 0; j < 8; j = j + 1) begin
                    check_against_ref(boundary_vals[i], boundary_vals[j], op[3:0]);
                end
            end
        end

        // --- Deterministic pseudo-random sweep (1000 vectors across all 16 opcodes) ---
        for (i = 0; i < 1000; i = i + 1) begin
            prng_seed = prng_seed * 32'd1664525 + 32'd1013904223;
            check_against_ref(prng_seed[31:24], prng_seed[23:16], prng_seed[15:12]);
        end

        $display("==========================================================================================");
        $display(" Simulation summary: %0d passed, %0d failed", pass_count, fail_count);
        $display(" Waveform written to alu_waveform.vcd");
        $display("==========================================================================================");

        if (fail_count != 0) begin
            $fatal(1, "ALU verification failed with %0d error(s).", fail_count);
        end

        $finish;
    end

endmodule
