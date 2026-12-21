IVERILOG ?= iverilog
VVP      ?= vvp
GTKWAVE  ?= gtkwave

SIM_BIN  := alu_sim
VCD_FILE := alu_waveform.vcd
SRCS     := alu.v alu_tb.v

.PHONY: all sim wave clean

all: sim

sim: $(SIM_BIN)
	$(VVP) $(SIM_BIN)

$(SIM_BIN): $(SRCS)
	$(IVERILOG) -Wall -g2012 -o $(SIM_BIN) $(SRCS)

wave: sim
	$(GTKWAVE) $(VCD_FILE) &

clean:
	rm -f $(SIM_BIN) $(VCD_FILE) a.out result.zip
