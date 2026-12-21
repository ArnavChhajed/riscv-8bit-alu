# 8-bit RISC-V-Inspired ALU (Verilog)

A parameterized 8-bit Arithmetic Logic Unit written in Verilog, modeled after a RISC-V processor datapath. It implements 9 core operations, hardware-level status flags that distinguish signed vs. unsigned overflow at the bit level, and a self-checking Icarus Verilog testbench with VCD waveform output.

## Supported Operations

| Opcode (`4'b`) | Mnemonic | Operation | Description |
| :---: | :---: | :--- | :--- |
| `0000` | `ADD` | `a + b` | Addition with carry-out (`C`) and signed overflow (`V`) |
| `0001` | `SUB` | `a - b` | Subtraction with unsigned borrow (`C`) and signed overflow (`V`) |
| `0010` | `AND` | `a & b` | Bitwise AND |
| `0011` | `OR` | `a \| b` | Bitwise OR |
| `0100` | `XOR` | `a ^ b` | Bitwise XOR |
| `0101` | `NOT` | `~a` | Bitwise NOT of operand `a` |
| `0110` | `SLL` | `a << b[2:0]` | Logical left shift by lower `log2(WIDTH)` bits of `b` |
| `0111` | `SRL` | `a >> b[2:0]` | Logical right shift by lower `log2(WIDTH)` bits of `b` |
| `1000` | `SLT` | `$signed(a) < $signed(b)` | Signed set-less-than (`8'd1` if true, else `8'd0`) |

Unmapped opcodes (`1001`–`1111`) safely drive `result = 0`, `zero = 1`, and clear `carry`, `overflow`, and `negative`.

## Status Flags

- **`zero` (`Z`)**: Set when `result == 0`.
- **`negative` (`N`)**: Mirrors the MSB (`result[WIDTH-1]`), indicating a negative two's-complement result.
- **`carry` (`C`)**: Captures unsigned overflow out of the MSB via a `(WIDTH+1)`-bit intermediate result — carry-out on `ADD`, borrow on `SUB`, and `0` for non-arithmetic operations.
- **`overflow` (`V`)**: Detects signed two's-complement overflow at the bit level:
  - `ADD`: `(a[MSB] == b[MSB]) && (result[MSB] != a[MSB])`
  - `SUB`: `(a[MSB] != b[MSB]) && (result[MSB] != a[MSB])`
  - Cleared to `0` for all non-arithmetic operations.

## Running the Simulation

Requires [Icarus Verilog](https://steveicarus.github.io/iverilog/) (`iverilog` and `vvp`), and optionally [GTKWave](https://gtkwave.sourceforge.net/) for inspecting waveforms.

```bash
./run.sh
```

Or using `make`:

```bash
make sim    # compile with -Wall -g2012 and run self-checking testbench
make wave   # run simulation and open alu_waveform.vcd in GTKWave
make clean  # remove simulation artifacts
```

## Verification

`alu_tb.v` verifies the ALU with 2,061 self-checked test vectors:
1. **37 directed tests** covering all 9 opcodes, unmapped default opcodes, and all combinations of unsigned carry/borrow vs. signed overflow (recorded to `alu_waveform.vcd`).
2. **1,024 boundary-pair tests** sweeping 8 corner values (`0x00`, `0x01`, `0x07`, `0x7E`, `0x7F`, `0x80`, `0x81`, `0xFF`) across all 16 opcodes.
3. **1,000 pseudo-random tests** checked against a golden reference model.
