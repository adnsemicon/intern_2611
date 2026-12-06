# Parameterized Synchronous FIFO (`sync_fifo_top`)

**Milestone 1:** Parameterized Synchronous FIFO with Valid/Ready FWFT Interface  
**Top Module:** `sync_fifo_top`  
**Testbench:** `sync_fifo_tb`

---

## 1. Overview

This project implements and verifies a simplified, parameterizable **Synchronous FIFO** in SystemVerilog (IEEE 1800-2017) with a standard **Valid/Ready** handshake protocol, **First-Word Fall-Through (FWFT)** read semantics, optional **empty-FIFO bypass** (`ALLOW_FALLTHROUGH`), and **full-FIFO simultaneous read/write**:

- **Parameterized Width, Depth & Fall-Through:** `DATA_WIDTH` (default `8`), `ADDR_W` (default `4`, giving `DEPTH = 2^ADDR_W = 16`), and `ALLOW_FALLTHROUGH` (default `1'b0`).
- **No Separate Count Register or `count_o`:** Occupancy state is tracked purely by `(ADDR_W + 1)`-bit inline `wr_ptr` and `rd_ptr` registers in a single `always_ff` block and their `empty` / `full` comparisons.
- **Optional Empty-FIFO Bypass (`ALLOW_FALLTHROUGH = 1`):** `ft_empty = ALLOW_FALLTHROUGH & empty` switches `data_out_o = ft_empty ? data_in_i : mem_rd_data` and asserts `data_out_valid_o = arst_ni & (~empty | (ft_empty & data_in_valid_i))`. With `data_out_ready_i = 1` and `data_in_valid_i = 1`, `byp = ft_empty & data_in_valid_i & data_out_ready_i` gates off `wr_en` (and `rd_en = 0`) for zero-cycle pass-through without touching RAM or pointers; with `data_out_ready_i = 0`, `byp = 0` so `wr_en` captures `data_in_i` into `fifo_mem` on `posedge clk_i`.
- **Full-FIFO Simultaneous Read + Write:** `data_in_ready_o = arst_ni & (~full | data_out_ready_i)` enables a same-cycle write while full whenever `data_out_ready_i = 1`, with zero combinational loops. Combinational read of `mem[rd_ptr[ADDR_W-1:0]]` completes before `posedge clk_i` overwrites `mem[wr_ptr[ADDR_W-1:0]]`.
- **Asynchronous Active-Low Reset:** `arst_ni` clears `wr_ptr`/`rd_ptr` and forces `data_in_ready_o = 0` and `data_out_valid_o = 0` immediately while asserted.

---

## 2. Directory Structure

```text
FIFO/
├── documents/
│   ├── src/
│   │   ├── sync_fifo.md                         # Architectural & functional specification
│   │   ├── sync_fifo_architecture_no_count.drawio # High-level no-count block diagram (editable source)
│   │   ├── sync_fifo_architecture_no_count.svg  # High-level no-count block diagram
│   │   ├── sync_fifo_top_microarchitecture.drawio # Detailed microarchitecture diagram (editable source)
│   │   ├── sync_fifo_top_microarchitecture.svg  # Detailed microarchitecture diagram
│   │   ├── sync_fifo_pinout.drawio              # Top-level pinout diagram (editable source)
│   │   └── sync_fifo_pinout.svg                 # Top-level pinout diagram
│   └── tb/
│       └── sync_fifo_tb.md                      # Verification plan (TC1-TC6)
├── interface/
│   └── sync_fifo_if.sv                          # Bundled SystemVerilog interface
├── source/
│   ├── sync_fifo_top.sv                         # Top-level synchronous FIFO
│   └── fifo_mem.sv                              # Dual-port RAM (sync write, combinational FWFT read)
├── testbench/
│   ├── sync_fifo_tb.sv                          # Top-level testbench (DUT/IF, helpers, +TEST= dispatch)
│   └── sync_fifo_tb/
│       ├── tc1_reset.sv                         # TC1: Asynchronous reset
│       ├── tc2_overflow.sv                      # TC2: Overflow / full backpressure
│       ├── tc3_underflow.sv                     # TC3: Underflow / empty protection
│       ├── tc4_fallthrough.sv                   # TC4: ALLOW_FALLTHROUGH=0 vs 1
│       ├── tc5_full_sim_rw.sv                   # TC5: Full simultaneous read + write
│       └── tc6_wrap_around.sv                   # TC6: Pointer wrap-around (no count block)
├── .gitignore
├── Makefile                                     # Vivado xsim build & simulation automation
└── README.md
```

---

## 3. Architecture & Pinout

- **High-Level Architecture (No Count):** [documents/src/sync_fifo_architecture_no_count.svg](documents/src/sync_fifo_architecture_no_count.svg) ([.drawio source](documents/src/sync_fifo_architecture_no_count.drawio))
- **Top-Level Pinout:** [documents/src/sync_fifo_pinout.svg](documents/src/sync_fifo_pinout.svg) ([.drawio source](documents/src/sync_fifo_pinout.drawio))
- **Microarchitecture Diagram:** [documents/src/sync_fifo_top_microarchitecture.svg](documents/src/sync_fifo_top_microarchitecture.svg) ([.drawio source](documents/src/sync_fifo_top_microarchitecture.drawio))
- **RTL Specification:** [documents/src/sync_fifo.md](documents/src/sync_fifo.md)
- **Verification Plan:** [documents/tb/sync_fifo_tb.md](documents/tb/sync_fifo_tb.md)

---

## 4. Verification Summary (`TC1`–`TC6`)

`testbench/sync_fifo_tb.sv` instantiates `u_dut` (`ALLOW_FALLTHROUGH = 1'b0`) and `u_dut_ft` (`ALLOW_FALLTHROUGH = 1'b1`) with `DATA_WIDTH = 8`, `ADDR_W = 4` (`DEPTH = 16`) and verifies:
- **TC1 (`u_dut`):** Asynchronous reset between clock edges, reset-time input suppression, and post-reset clean transfer
- **TC2 (`u_dut`):** Overflow protection when full (`data_in_ready_o = 0` when `data_out_ready_i = 0`, stored entries preserved)
- **TC3 (`u_dut`):** Underflow protection when empty (`data_out_valid_o = 0` when `data_in_valid_i = 0`, no pointer drift)
- **TC4 (`u_dut` & `u_dut_ft`):** `ALLOW_FALLTHROUGH = 0` vs `ALLOW_FALLTHROUGH = 1`: verifies no combinational bypass on `u_dut`, and on `u_dut_ft` verifies immediate pass-through when `data_out_ready_i = 1` (`byp = 1`), RAM capture when `data_out_ready_i = 0` (`byp = 0`), and non-bypass when non-empty (`ft_empty = 0`)
- **TC5 (`u_dut`):** Full-FIFO simultaneous read + write for 3 consecutive cycles: `data_in_ready_o = 1` when `data_out_ready_i = 1`, old front read out, new word written on `posedge clk_i`, FIFO stays full, and full drain in order
- **TC6 (`u_dut`):** Pointer wrap-around & pointer-based full/empty (no count block) across address and MSB wrap-around boundaries and continuous streaming

---

## 5. How to Run Simulation (Vivado Only)

```sh
make all                 # Clean, compile, elaborate, and run all tests (TC1-TC6)
make run TEST=tc4        # Run an individual test case (tc1..tc6)
```

Waveforms are dumped to `dump.vcd` inside `build/`.
