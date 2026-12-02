# Parameterized Synchronous FIFO (`sync_fifo_top`)

**Architectural & Functional Specification**

---

## 1. Overview

`sync_fifo_top` is a parameterizable, single-clock **Synchronous FIFO** implemented in SystemVerilog with a standard **Valid/Ready** handshake interface and **First-Word Fall-Through (FWFT)** read behavior.

### Key Features

- **Valid/Ready Flow Control:** Standard producer (`data_in_valid_i` / `data_in_ready_o`) and consumer (`data_out_valid_o` / `data_out_ready_i`) handshakes with zero-loss backpressure.
- **First-Word Fall-Through (FWFT):** Combinational read presents the oldest unread entry on `data_out_o` immediately whenever `data_out_valid_o` is asserted.
- **Strict Registered-Flag Decoupling:** `data_in_ready_o` and `data_out_valid_o` derive exclusively from registered `(FIFO_SIZE + 1)`-bit pointers (`wr_ptr_reg`, `rd_ptr_reg`) and `arst_ni`, eliminating combinational loops across producer and consumer interfaces.
- **Exact Occupancy Reporting:** `count_o` provides real-time word occupancy (`0` through `2^FIFO_SIZE`).
- **Asynchronous Active-Low Reset:** `arst_ni` immediately suppresses ready/valid outputs and resets pointers to zero.

---

## 2. Parameter Specifications

| Parameter    |         Type         |     Default     | Description                                                                  |
| :----------- | :------------------: | :-------------: | :--------------------------------------------------------------------------- |
| `DATA_WIDTH` |        `int`         |       `8`       | Width of each data word in bits                                              |
| `FIFO_SIZE`  |        `int`         |       `4`       | Log2 of FIFO depth (`DEPTH = 2^FIFO_SIZE = 16` words)                        |
| `PTR_WIDTH`  | `int` (`localparam`) | `FIFO_SIZE + 1` | Pointer width including the MSB wrap-around bit (`5` bits for `FIFO_SIZE=4`) |

---

## 3. Top-Level Interface (`sync_fifo_top`)

### 3.1 Pinout Diagram

![Synchronous FIFO Pinout Diagram](sync_fifo_pinout.svg)

### 3.2 Port Descriptions

| Port Name          | Direction |      Width      | Description                                                                                           |
| :----------------- | :-------: | :-------------: | :---------------------------------------------------------------------------------------------------- |
| `clk_i`            |   Input   |       `1`       | System clock; pointers and memory writes update on `posedge clk_i`                                    |
| `arst_ni`          |   Input   |       `1`       | Asynchronous active-low reset; clears pointers and gates outputs low                                  |
| `data_in_i`        |   Input   |  `DATA_WIDTH`   | Write payload data                                                                                    |
| `data_in_valid_i`  |   Input   |       `1`       | Producer asserts high when `data_in_i` is valid                                                       |
| `data_in_ready_o`  |  Output   |       `1`       | High when FIFO is not full and `arst_ni == 1`. Write commits on `data_in_valid_i & data_in_ready_o`   |
| `data_out_o`       |  Output   |  `DATA_WIDTH`   | Read payload presenting oldest unread word (FWFT)                                                     |
| `data_out_valid_o` |  Output   |       `1`       | High when FIFO is non-empty and `arst_ni == 1`. Read commits on `data_out_valid_o & data_out_ready_i` |
| `data_out_ready_i` |   Input   |       `1`       | Consumer asserts high when ready to accept `data_out_o`                                               |
| `count_o`          |  Output   | `FIFO_SIZE + 1` | Current number of stored words (`0` to `2^FIFO_SIZE`)                                                 |

---

## 4. Internal Architecture & Submodule Decomposition

![Synchronous FIFO Microarchitecture Diagram](sync_fifo_top_microarchitecture.svg)

Editable source: [sync_fifo_top_microarchitecture.drawio](sync_fifo_top_microarchitecture.drawio)

1. **`source/sync_fifo_top.sv`**: Top-level integration, handshake detection (`in_hs`, `out_hs`), pointer increment logic, and full/empty/count generation.
2. **`source/fifo_mem.sv`**: Dual-port RAM array of size `DEPTH = 1 << FIFO_SIZE` and width `DATA_WIDTH`. Performs synchronous write on `posedge clk_i` when write enable (`in_hs`) is asserted, and combinational read for FWFT operation. Memory contents are not cleared on reset; only pointers and visible flags reset.
3. **`source/fifo_reg.sv`**: Clock-enabled flip-flop register with asynchronous active-low reset (`arst_ni`) storing `wr_ptr_reg` and `rd_ptr_reg`.
4. **`interface/sync_fifo_if.sv`**: SystemVerilog interface bundling all `sync_fifo_top` signals for simulation and integration.

---

## 5. Pointer, Full/Empty & Handshake Logic

### 5.1 Handshake Rules

- **Write Commit:** Occurs on `posedge clk_i` when both `data_in_valid_i` and `data_in_ready_o` are high (`in_hs`).
- **Read Commit:** Occurs on `posedge clk_i` when both `data_out_valid_o` and `data_out_ready_i` are high (`out_hs`).
- **Simultaneous Read & Write:** Both `in_hs` and `out_hs` may commit on the same rising clock edge whenever `0 < count_o < DEPTH`, leaving `count_o` unchanged on the following cycle.

### 5.2 Pointer Arithmetic & Status Flags

Pointers are `(FIFO_SIZE + 1)` bits wide. The lower `FIFO_SIZE` bits address `fifo_mem`, while the MSB tracks wrap-around parity:

| Signal                              | Functional Behavior                                                                                  |
| :---------------------------------- | :--------------------------------------------------------------------------------------------------- |
| **Full (`fifo_full`)**              | Asserted when the write and read pointer MSBs differ while all lower `FIFO_SIZE` address bits match. |
| **Empty (`fifo_empty`)**            | Asserted when the full `(FIFO_SIZE + 1)`-bit write and read pointers are equal.                      |
| **Write Ready (`data_in_ready_o`)** | High when reset is released (`arst_ni == 1`) and the FIFO is not full.                               |
| **Read Valid (`data_out_valid_o`)** | High when reset is released (`arst_ni == 1`) and the FIFO is not empty.                              |
| **Occupancy (`count_o`)**           | Unsigned difference `wr_ptr_reg - rd_ptr_reg`, ranging from `0` to `DEPTH`.                          |
