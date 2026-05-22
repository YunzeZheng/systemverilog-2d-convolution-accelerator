# Implementation Notes

## Computation

The design computes a 2D convolution with bias:

```text
Y[r][c] = B + sum_i sum_j X[r+i][c+j] * W[i][j]
```

The output matrix is streamed in row-major order. Runtime `K` controls the active kernel size while `MAXK` controls the maximum hardware-supported kernel size.

## Control flow

The top-level `Conv` FSM uses these major phases:

1. **IDLE**: Wait for `input_mems` to finish loading `W`, `B`, and `X`.
2. **SET_ADDR**: Present row-major addresses for the next `X` and `W` reads.
3. **COMPUTE**: Feed valid operands into `mac_pipe`; initialize the accumulator with bias on the first product of each output element.
4. **MAC_PIPE_1 / MAC_PIPE_2**: Allow MAC pipeline latency to settle before writing the final value.
5. **DONE**: Pulse `compute_finished` so the input memory block can accept the next input transaction.

## Addressing

- `X[r+i][c+j]` maps to `(r_curr + i) * C + (c_curr + j)`.
- `W[i][j]` maps to `i * K + j`.

## FIFO behavior

The output FIFO decouples convolution generation from output stream backpressure. It asserts `OUT_AXIS_TVALID` when non-empty and `IN_AXIS_TREADY` when not full.

In this GitHub-ready cleanup, the FIFO ready logic was adjusted to compare `capacity` against `DEPTH`, and the capacity counter reset connection was added. Re-run simulation after this cleanup before using the repository as a final reference.

## Recommended public verification table

Fill this in after rerunning simulation/synthesis:

| INW | R | C | MAXK | TVALID prob | TREADY prob | Tests | Result | Notes |
|---:|---:|---:|---:|---:|---:|---:|---|---|
| 18 | 9 | 8 | 5 | 1.0 | 1.0 | TBD | TBD | Basic full-speed stream |
| 18 | 9 | 8 | 5 | 0.5 | 0.5 | TBD | TBD | Random handshakes |
| 24 | 16 | 17 | 9 | 0.5 | 0.5 | TBD | TBD | Larger design |
