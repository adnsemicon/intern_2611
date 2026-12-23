# APB3 Dual-CDC FIFO Loopback Slave
**Architectural & Functional Specification Proposal**

**Author:** Shantanu Paul  
**Module Name:** `apb3_slave_top`  

---

## 1. Project Overview

The **`apb3_slave_top`** is a parameterized APB3 slave peripheral operating in a **100 MHz** register domain (`pclk`) and coupled to a **133 MHz** loopback domain (`clk_133`) through two depth-4, 16-bit **`cdc_fifo_top`** asynchronous FIFO instances reused from `Z:\CDC\cdc_fifo_and_tb`.

Data written to the `DOUT` register enters `CDC FIFO OUT`, crosses into the 133 MHz clock domain, passes through a ready-valid loopback path into `CDC FIFO IN`, and crosses back into the 100 MHz domain where it is read from the `DIN` register. A control register (`CTRL`) provides level-sensitive flush control for both FIFOs, while a status register (`STAT`) exposes per-FIFO and combined occupancy counts.

### Key Features:
- **APB3 Compliant Slave Interface:** Standard AMBA APB3 register interface (`paddr`, `pwrite`, `psel`, `penable`, `pwdata`, `prdata`, `pready`, `pslverr`) with no APB4-only signals (`pstrb`/`pprot`).
- **Dual-CDC FIFO Loopback:** Two depth-4, 16-bit `cdc_fifo_top` instances (`CDC FIFO OUT`: 100 MHz → 133 MHz; `CDC FIFO IN`: 133 MHz → 100 MHz) reused directly from `Z:\CDC\cdc_fifo_and_tb`.
- **Independent Clock & Reset Domains:** Separate active-low resets (`presetn` for 100 MHz APB3 domain, `rst_133_n` for 133 MHz loopback domain) preserve domain isolation.
- **Hardware Backpressure & Error Reporting:** Inserts APB3 wait states (`pready = 0`) on a full `DOUT` write or empty `DIN` read, and asserts `pslverr = 1` on RO/WO access violations.
- **16-Bit Register Map with WARL Reserved Bits:** Four 16-bit registers (`CTRL`, `STAT`, `DOUT`, `DIN`) at 2-bit word addresses `0x0`–`0x3`; unused/reserved bits follow Write Any Read Legal (`WARL`) behavior and always read `0`.
- **Occupancy Visibility & Flush Control:** Real-time `COUNT_OUT` (0–4), `COUNT_IN` (0–4), and total `COUNT` (0–8) monitoring in `STAT`, plus level-sensitive `CTRL.FLUSH` clearing both CDC FIFOs.

### Repository Directory Structure
```text
intern_2611/
├── Document/
│   ├── apb3_slave.md                   # Master design specification proposal
│   ├── APB3_SLAVE_REGISTERS.md         # Detailed register & bitfield specification
│   ├── apb3_slave_architecture.svg     # Architecture block diagram
│   └── apb3_slave_architecture.drawio  # Architecture diagram (editable source)
├── interface/
│   └── apb3_if.sv                      # APB3 SystemVerilog interface (planned)
├── source/
│   ├── apb3_slave_top.sv               # Top-level wrapper integrating APB3, FIFOs & loopback (planned)
│   ├── apb3_reg_if.sv                  # APB3 protocol handler & register file (planned)
│   ├── cdc_fifo_top.sv                 # Reused from Z:\CDC\cdc_fifo_and_tb (planned)
│   ├── cdc_2ff_sync.sv                 # Reused from Z:\CDC\cdc_fifo_and_tb (planned)
│   ├── cdc_bin2gray.sv                 # Reused from Z:\CDC\cdc_fifo_and_tb (planned)
│   ├── cdc_gray2bin.sv                 # Reused from Z:\CDC\cdc_fifo_and_tb (planned)
│   ├── cdc_fifo_mem.sv                 # Reused from Z:\CDC\cdc_fifo_and_tb (planned)
│   └── fifo_reg.sv                     # Reused from Z:\CDC\cdc_fifo_and_tb (planned)
├── testbench/
│   └── apb3_slave_tb.sv                # Self-checking simulation testbench (planned)
├── Makefile                            # Vivado xsim automation Makefile
└── README.md                           # Repository starter guide
```

---

## 2. Parameter Specifications

| Parameter | Type | Default / Scope | Description |
| :--- | :---: | :---: | :--- |
| `ADDR_WIDTH` | `int` | Top Instantiation (`2`) | APB3 word address width (2-bit address selecting `0x0`–`0x3`). |
| `DATA_WIDTH` | `int` | Top Instantiation (`16`) | Width of APB3 registers, `pwdata`/`prdata`, and CDC FIFO data words. |
| `FIFO_SIZE` | `int` | Top Instantiation (`2`) | Log2 of each CDC FIFO depth (`DEPTH = 2^FIFO_SIZE = 4` entries). |
| `SYNC_STAGES` | `int` | Top Instantiation (`2`) | Number of flip-flop stages in each `cdc_2ff_sync` pointer synchronizer. |
| `PTR_WIDTH` | `int` | `FIFO_SIZE + 1` | FIFO pointer width including wrap-around bit (`PTR_WIDTH = 3`). |

---

## 3. Top-Level Module Interface (`apb3_slave_top`)

The top-level module exposes a dual-clock, dual-reset interface combining the 100 MHz AMBA APB3 slave signals with the 133 MHz loopback clock and reset. APB4-only signals (`pstrb`, `pprot`) are intentionally omitted.

| Port Name | Direction | Width | Domain | Description & Functionality |
| :--- | :---: | :---: | :---: | :--- |
| `pclk` | Input | `1` | 100 MHz | **APB3 Clock:** Reference clock for APB3 register interface, `CDC FIFO OUT` write side, and `CDC FIFO IN` read side. |
| `presetn` | Input | `1` | 100 MHz | **APB3 Reset:** Active-low reset for the 100 MHz APB3 register domain and 100 MHz FIFO endpoints. |
| `clk_133` | Input | `1` | 133 MHz | **Loopback Clock:** Reference clock for the 133 MHz loopback logic, `CDC FIFO OUT` read side, and `CDC FIFO IN` write side. |
| `rst_133_n` | Input | `1` | 133 MHz | **Loopback Reset:** Active-low reset for the 133 MHz loopback domain and 133 MHz FIFO endpoints. |
| `paddr` | Input | `ADDR_WIDTH` | 100 MHz | **Address Bus:** 2-bit word address selecting `CTRL` (`0x0`), `STAT` (`0x1`), `DOUT` (`0x2`), or `DIN` (`0x3`). |
| `pwrite` | Input | `1` | 100 MHz | **Direction:** `1` selects a write transfer; `0` selects a read transfer. |
| `psel` | Input | `1` | 100 MHz | **Slave Select:** Asserted when this slave is targeted by the APB3 master. |
| `penable` | Input | `1` | 100 MHz | **Enable Strobe:** Asserted during the `ACCESS` phase of an APB3 transfer. |
| `pwdata` | Input | `DATA_WIDTH` | 100 MHz | **Write Data:** 16-bit write payload driven by the APB3 master. |
| `prdata` | Output | `DATA_WIDTH` | 100 MHz | **Read Data:** 16-bit read payload returned to the APB3 master (`0` for reserved bits and `WO` reads). |
| `pready` | Output | `1` | 100 MHz | **Ready / Wait State:** Driven `0` to stall a `DOUT` write when `CDC FIFO OUT` is full or a `DIN` read when `CDC FIFO IN` is empty; `1` otherwise. |
| `pslverr` | Output | `1` | 100 MHz | **Slave Error:** Asserted (`1`) during the completing cycle of an illegal write to an `RO` register (`STAT`, `DIN`) or read from a `WO` register (`DOUT`); `0` otherwise. |

---

## 4. SystemVerilog Interface (`interface/apb3_if.sv`)

| Phase | `psel` | `penable` | `pready` | Behavior |
| :--- | :---: | :---: | :---: | :--- |
| `IDLE` | `0` | `0` | `1` | No transfer active; bus signals quiescent. |
| `SETUP` | `1` | `0` | `1` | Master drives `paddr`, `pwrite`, and (for writes) `pwdata` for one `pclk` cycle. |
| `ACCESS` | `1` | `1` | `1` | Transfer completes on the rising `pclk` edge; slave updates `prdata` and `pslverr`. |
| `WAIT` | `1` | `1` | `0` | Slave extends the `ACCESS` phase (full `DOUT` write or empty `DIN` read) until `pready = 1`. |

---

## 5. Architecture & Submodule Decomposition

![APB3 Slave Architecture Block Diagram](apb3_slave_architecture.svg)

---

## 6. Register Map Summary

All registers are 16-bit (`15:0`), mapped on 2-bit word addresses (`ADDR_WIDTH = 2`), and reset to `0x0000`. Unused/reserved bits implement `WARL` behavior (always reading `0`).

| Register | Address | Reset Value | Type | Description |
| :--- | :--- | :--- | :--- | :--- |
| `CTRL` | `0x0` | `0x0000` | `RW` | Control register for APB3 slave FIFO operation (`[0] FLUSH`, `[15:1]` reserved `WARL`). |
| `STAT` | `0x1` | `0x0000` | `RO` | Status register for CDC FIFO entry counts (`[3:0] COUNT`, `[6:4] COUNT_OUT`, `[9:7] COUNT_IN`, `[15:10]` reserved `WARL`). |
| `DOUT` | `0x2` | `0x0000` | `WO` | Output data register for writing to `CDC FIFO OUT` (`[15:0] DATA_OUT`). |
| `DIN` | `0x3` | `0x0000` | `RO` | Input data register for reading from `CDC FIFO IN` (`[15:0] DATA_IN`). |

For complete bitfield layouts, reset values, and access semantics, see [APB3_SLAVE_REGISTERS.md](APB3_SLAVE_REGISTERS.md).

---

## 7. CDC, Loopback & Flush Behavior

- **Gray-Code Sync:** Gray pointers cross via 2-stage `cdc_2ff_sync` (2–3 cycle latency, pessimistic full/empty).
- **Loopback:** Transfers `rd_data` → `wr_data` on `clk_133` when `!out_empty && !in_full`.
- **Counts (`STAT`):** `COUNT_OUT` (`6:4`, 0–4), `COUNT_IN` (`9:7`, 0–4), `COUNT` (`3:0`, `COUNT_IN + COUNT_OUT`, 0–8).
- **Flush (`CTRL[0]`):** Level-sensitive; `1` flushes both FIFOs, `0` resumes operation.

---

## 8. Design Notes

- Independent resets: `presetn` (100 MHz) and `rst_133_n` (133 MHz).
- Wait states: `pready = 0` on full `DOUT` write or empty `DIN` read.
- Errors: `pslverr = 1` on RO write (`STAT`, `DIN`) or WO read (`DOUT`).
- Reserved bits: `WARL` (writes accepted, reads return `0`).
- Synchronizer latency: 2–3 destination clock cycles.
- FWFT reads: Oldest unread word is available immediately when `data_out_valid_o` is high.
- Reuse: `cdc_fifo_top` and its 5 submodules come directly from `Z:\CDC\cdc_fifo_and_tb`.

---

## 9. Simulation & Build Guide

```bash
make simulate TOP=apb3_slave_tb
make clean
```
