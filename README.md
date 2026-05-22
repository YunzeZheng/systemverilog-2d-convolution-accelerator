# 2D Convolution Hardware Accelerator

SystemVerilog implementation of a parameterized streaming 2D convolution engine with bias. The design receives input matrices through an AXI-Stream style interface, stores input/weight data in local memories, computes convolution outputs using a pipelined multiply-accumulate datapath, and streams results through an output FIFO.

> Portfolio note: this repository intentionally does **not** include the original course handout, instructor-provided testbench, helper C file, generated waveform dumps, simulator work libraries, or machine-specific setup scripts. Keep those private unless your instructor explicitly allows public release.

## Features

- Parameterized input width, input matrix shape, and maximum kernel size: `INW`, `R`, `C`, `MAXK`
- Top-level module: `Conv`
- AXI-Stream style input/output handshakes
- Row-major input memory addressing for `X[r+i][c+j]` and `W[i][j]`
- Runtime kernel size `K` and bias `B`
- Pipelined MAC unit for multiply-accumulate operations
- Output FIFO sized to hold one output row in the legal minimum-`K` case

## Architecture

```text
AXI-Stream Input
      |
      v
+----------------+       X/W/B/K        +----------------+      result      +-------------+
| input_mems.sv  | -------------------> |   Conv FSM     | ---------------> | fifo_out.sv |
| X/W memories   | <--- read addresses  | + mac_pipe.sv  |                  | output FIFO |
+----------------+                      +----------------+                  +-------------+
                                                                                  |
                                                                                  v
                                                                            AXI-Stream Output
```

The top-level FSM waits for `input_mems` to assert `inputs_loaded`, then walks through the output coordinates `(r, c)` and kernel coordinates `(i, j)`. For each output element, the accumulator is initialized with the bias value `B`, then the design accumulates `K × K` products from the input window and weight matrix. After the MAC pipeline is flushed, the output is written into the FIFO when `IN_AXIS_TREADY` is high. At the end of the full output matrix, `compute_finished` is pulsed so the input memory block can accept a new transaction.

## Repository structure

```text
.
├── README.md
├── .gitignore
├── filelist.f
├── docs/
│   ├── github_upload_checklist.md
│   └── implementation_notes.md
└── src/
    ├── Conv.sv
    ├── input_mems.sv
    ├── mac_pipe.sv
    └── fifo_out.sv
```

## Main modules

| File | Purpose |
|---|---|
| `src/Conv.sv` | Top-level control FSM, address generation, MAC control, FIFO write control |
| `src/input_mems.sv` | Loads/stores `W`, `B`, and `X`; provides read ports for computation |
| `src/mac_pipe.sv` | Signed pipelined multiply-accumulate datapath |
| `src/fifo_out.sv` | AXI-Stream style output FIFO |

## Build / simulation notes

This repo includes a `filelist.f` for tools that accept file-list based compilation:

```bash
# Example only; replace with your local simulator command and your own testbench.
vlog -sv -f filelist.f your_testbench.sv
vsim -c your_testbench -do "run -all; quit"
```

For a public portfolio repo, add a short verification summary rather than uploading instructor-provided tests. Good things to include:

- Parameter sets tested
- Random-valid/random-ready handshake scenarios tested
- Whether the design passed functional simulation
- Synthesis clock period, area, and power if available

## Notes before publishing

- Do not commit generated files such as `dump.vcd`, `vsim.wlf`, `work/`, `.qdb`, `.qpg`, or `.qtl`.
- Do not commit private school paths, usernames, or instructor-provided files.
- If this came from a class project, consider making the repository private, or publish only after confirming public release is allowed.
- Before presenting this on a resume, rerun simulation with legal parameter sets and add a clean verification table.

## Suggested GitHub description

> Parameterized SystemVerilog 2D convolution accelerator with AXI-Stream interfaces, local input/weight memories, pipelined MAC datapath, and output FIFO control.
