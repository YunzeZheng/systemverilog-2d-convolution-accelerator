#!/usr/bin/env bash
set -euo pipefail

# Example wrapper only. Add your own testbench path before running.
# This repository does not include instructor-provided testbenches.

TB=${1:-your_testbench.sv}
TOP=${2:-your_testbench}

vlog -sv -f filelist.f "$TB"
vsim -c "$TOP" -do "run -all; quit"
