#!/usr/bin/env bash
set -euo pipefail

iverilog -Wall -g2012 -o alu_sim alu.v alu_tb.v
vvp alu_sim
