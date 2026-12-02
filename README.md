# Parameterized Synchronous FIFO (`sync_fifo_top`)

**Milestone 1:** Parameterized Synchronous FIFO with Valid/Ready FWFT Interface  
**Top Module:** `sync_fifo_top`  
**Testbench:** `sync_fifo_tb`

---

## 1. Overview

This project implements and verifies a parameterizable **Synchronous FIFO** in SystemVerilog (IEEE 1800-2017) with a standard **Valid/Ready** handshake protocol and **First-Word Fall-Through (FWFT)** read semantics:

- **Parameterized Width & Depth:** `DATA_WIDTH` (default `8`) and `FIFO_SIZE` (default `4`, giving `DEPTH = 2^FIFO_SIZE = 16`).
- **Valid/Ready FWFT Interface:** Zero-cycle combinational read presentation (`data_out_o`) with registered-pointer flow-control decoupling (`data_in_ready_o` and `data_out_valid_o` have no combinational I/O cross-paths).
- **Real-Time Occupancy Counter:** `count_o` reports exact stored word count (`0` to `DEPTH`).
- **Asynchronous Active-Low Reset:** `arst_ni` clears pointers and forces `data_in_ready_o = 0` and `data_out_valid_o = 0` immediately while asserted.

---

## 2. Directory Structure

```text
FIFO/
├── documents/
│   ├── src/
│   │   ├── sync_fifo.md                         # Architectural & functional specification
│   │   ├── sync_fifo_top_microarchitecture.drawio # Microarchitecture diagram (editable source)
│   │   ├── sync_fifo_top_microarchitecture.svg  # Microarchitecture diagram
│   │   ├── sync_fifo_pinout.drawio              # Top-level pinout diagram (editable source)
│   │   └── sync_fifo_pinout.svg                 # Top-level pinout diagram
│   └── tb/
│       └── sync_fifo_tb.md                      # Verification plan, TC1-TC5 & error injection matrix
├── interface/
│   └── sync_fifo_if.sv                          # Bundled SystemVerilog interface
├── source/
│   ├── sync_fifo_top.sv                         # Top-level synchronous FIFO
│   ├── fifo_mem.sv                              # Dual-port RAM (sync write, combinational FWFT read)
│   └── fifo_reg.sv                              # Clock-enabled register with async active-low reset
├── testbench/
│   └── sync_fifo_tb.sv                          # TC1-TC5 self-checking testbench + +INJECT=1..10
├── .gitignore
├── Makefile                                     # Vivado xsim build & simulation automation
└── README.md
```

---

## 3. Architecture & Pinout

- **Top-Level Pinout:** [documents/src/sync_fifo_pinout.svg](documents/src/sync_fifo_pinout.svg) ([.drawio source](documents/src/sync_fifo_pinout.drawio))
- **Microarchitecture Diagram:** [documents/src/sync_fifo_top_microarchitecture.svg](documents/src/sync_fifo_top_microarchitecture.svg) ([.drawio source](documents/src/sync_fifo_top_microarchitecture.drawio))
- **RTL Specification:** [documents/src/sync_fifo.md](documents/src/sync_fifo.md)
- **Verification Plan:** [documents/tb/sync_fifo_tb.md](documents/tb/sync_fifo_tb.md)

---

## 4. Verification Summary (`TC1`–`TC5` + Error Injection)

`testbench/sync_fifo_tb.sv` verifies:
- **TC1:** Asynchronous reset between clock edges, reset-time input suppression, and post-reset clean transfer
- **TC2:** Overflow protection when full (head/contents preserved across stalled writes)
- **TC3:** Underflow protection when empty (initial and post-drain, no pointer drift)
- **TC4:** Simultaneous read/write at boundaries (`full`, `empty`, `count=1`, `count=15`)
- **TC5:** Pointer wrap-around (`15→0` near-empty/near-full + 4,500 sequential random cycles across producer-heavy/consumer-heavy/balanced regimes)
- **Error Injection (`+INJECT=1..10`):** Negative testing of every checker in the testbench

---

## 5. How to Run Simulation

### Vivado Simulation
```sh
xvlog -sv interface/sync_fifo_if.sv source/fifo_reg.sv source/fifo_mem.sv source/sync_fifo_top.sv testbench/sync_fifo_tb.sv
xelab sync_fifo_tb -s snap_sync_fifo_tb -debug all
xsim snap_sync_fifo_tb -testplusarg INJECT=0 -runall
```

Waveforms are dumped to `dump.vcd` inside the simulation working directory.
