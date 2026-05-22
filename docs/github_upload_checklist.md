# GitHub Upload Checklist

## Safe to include

- `src/Conv.sv`
- `src/input_mems.sv`
- `src/mac_pipe.sv`
- `src/fifo_out.sv`
- Your own README and implementation notes
- Your own diagrams, if you draw them yourself
- Your own synthesis/verification summary tables

## Keep out of the public repo

- Original assignment PDF or handout
- Instructor-provided testbench files
- Instructor-provided helper C files or scripts
- Generated waveforms: `*.vcd`, `*.wlf`, `*.fst`
- Simulator work libraries: `work/`, `*.qdb`, `*.qpg`, `*.qtl`
- Machine-specific paths or usernames
- Error logs or old failed parameter runs unless you are documenting debugging intentionally

## Before pushing

```bash
git init
git add .
git status
git commit -m "Add SystemVerilog 2D convolution accelerator"
git branch -M main
git remote add origin <your-repo-url>
git push -u origin main
```

Recommended repo name:

```text
systemverilog-2d-convolution-accelerator
```
