# Parameterized Valid-Ready FIFO

A synchronous, single-clock FIFO in SystemVerilog with valid-ready handshakes, an occupancy count and optional fall-through.

## Parameters

| Parameter | Default | Description |
|---|---|---|
| `FIFO_SIZE` | 4 | log2 of the depth (depth = `2**FIFO_SIZE`, use 1 or more) |
| `DATA_WIDTH` | 8 | Data width in bits |
| `ALLOW_FALLTHROUGH` | 0 | Forward input to output when empty |

## Ports

| Port | Direction | Width | Description |
|---|---|---|---|
| `clk_i` | input | 1 | Clock |
| `arst_ni` | input | 1 | Asynchronous reset, active low |
| `data_in_i` | input | `DATA_WIDTH` | Write data |
| `data_in_valid_i` | input | 1 | Write data is valid |
| `data_in_ready_o` | output | 1 | FIFO is not full |
| `data_out_o` | output | `DATA_WIDTH` | Read data |
| `data_out_valid_o` | output | 1 | Read data is valid |
| `data_out_ready_i` | input | 1 | Reader accepts data |
| `count_o` | output | `FIFO_SIZE+1` | Number of stored words |

## Block diagram

```fifo_microarchitecture.png
flowchart LR
    DIN[data_in_i] --> MEM[FIFO Memory]
    DIN --> MUX[Output MUX]
    MEM --> MUX --> DOUT[data_out_o]
    IN[data_in_valid_i] --> CTL[Handshake and Bypass Control]
    OR[data_out_ready_i] --> CTL
    CTL --> IR[data_in_ready_o]
    CTL --> OV[data_out_valid_o]
    CTL -->|write enable| MEM
    CTL -->|pointer enables| PTR[Write and Read Pointers]
    PTR -->|addresses| MEM
    PTR --> ST[Status Logic]
    ST -->|full, empty| CTL
    ST -->|empty select| MUX
    ST --> CNT[count_o]
```

## Operation

A transfer happens on a rising clock edge when valid and ready are both high.

- `count_o = wr_ptr - rd_ptr`. The pointers carry an extra wraparound bit.
- Empty when `count_o == 0`; full when `count_o == 2**FIFO_SIZE`.
- With fall-through enabled and the FIFO empty, a simultaneous write and read bypasses the memory.

### Simultaneous read and write

| State | Write | Read | Count |
|---|---|---|---|
| Empty, fall-through off | accepted | no | +1 |
| Empty, fall-through on | bypassed | accepted | unchanged |
| Partly filled | accepted | accepted | unchanged |
| Full | rejected | accepted | -1 |

## Verification

| File | Purpose |
|---|---|
| `fifo_if.sv` | Signal interface |
| `tb_fifo.sv` | Basic write and read |
| `fifo_tb_boundary.sv` | Full, empty, overflow, underflow, simultaneous access |
| `fifo_tb_random.sv` | Random traffic checked against a queue model |

The testbenches use `FIFO_SIZE = 3` and `DATA_WIDTH = 32`.

```sh
vlog -sv -timescale 1ns/1ps fifo_if.sv fifo.sv tb_fifo.sv fifo_tb_boundary.sv fifo_tb_random.sv
vsim -c tb_fifo -do "run -all; quit"
vsim -c fifo_tb_boundary -do "run -all; quit"
vsim -c fifo_tb_random -do "run -all; quit"
vsim -c -gFT=1 fifo_tb_random -do "run -all; quit"
```

## Known limitations

- `data_in_ready_o` stays high during reset, but data offered then is not stored.
- A write is not accepted while full, even if a read occurs in the same cycle.
- Fall-through mode adds combinational paths from input to output.
- `arst_ni` should be released synchronously to `clk_i`.