# Synchronous FIFO

## Overview

`sync_fifo_top` is a parameterizable, single-clock **Synchronous FIFO** with a standard **Valid/Ready** handshake protocol on both the producer (write) and consumer (read) interfaces. It supports **First-Word Fall-Through (FWFT)** read semantics, optional zero-cycle **empty-FIFO bypass** (`ALLOW_FALLTHROUGH`), and **simultaneous read and write when full**, while tracking occupancy solely with write and read pointers (no separate occupancy counter).

## Key Features

- **Parameterizable Width & Depth:** Configurable `DATA_WIDTH` and `ADDR_W` (`DEPTH = 2^ADDR_W`).
- **Standard Valid/Ready Handshakes:** Zero-loss flow control on both write (`data_in_valid_i` / `data_in_ready_o`) and read (`data_out_valid_o` / `data_out_ready_i`) ports.
- **Pointer-Only Occupancy Tracking:** Uses `(ADDR_W + 1)`-bit `wr_ptr` and `rd_ptr` with MSB wrap-around comparison—no separate count register or `count_o` port.
- **First-Word Fall-Through (FWFT):** Combinational read presents the oldest stored entry on `data_out_o` whenever the FIFO is non-empty.
- **Optional Empty Bypass (`ALLOW_FALLTHROUGH`):** When set to `1`, incoming data on an empty FIFO forwards directly to `data_out_o` in the same cycle.
- **Full-FIFO Simultaneous Read + Write:** When full and the consumer is ready, `data_in_ready_o` asserts so a new word can be written in the same cycle the oldest word is read.
- **Asynchronous Active-Low Reset:** `arst_ni` immediately clears internal pointers and forces handshake outputs low.

## Parameters

| Name | Type | Default | Description |
| :--- | :---: | :---: | :--- |
| `DATA_WIDTH` | `int` | `8` | Width of each data word in bits. |
| `ADDR_W` | `int` | `4` | Address width (`log2` of FIFO depth). |
| `DEPTH` (derived) | `int` | `16` | Number of storage entries (`1 << ADDR_W`). |
| `ALLOW_FALLTHROUGH` | `bit` | `1'b0` | `0`: standard FWFT (1-cycle latency from empty); `1`: zero-cycle empty-FIFO bypass enabled. |

## Ports

### Global Signals

| Name | Direction | Width | Description |
| :--- | :---: | :---: | :--- |
| `clk_i` | Input | `1` | System clock; pointers and memory writes update on the rising edge. |
| `arst_ni` | Input | `1` | Asynchronous active-low reset; resets pointers and gates ready/valid outputs low. |

### Write Interface

| Name | Direction | Width | Description |
| :--- | :---: | :---: | :--- |
| `data_in_i` | Input | `DATA_WIDTH` | Write payload data from the producer. |
| `data_in_valid_i` | Input | `1` | Producer asserts high when `data_in_i` is valid. |
| `data_in_ready_o` | Output | `1` | Asserted when reset is inactive and the FIFO can accept a write (not full, or full with `data_out_ready_i` high). |

### Read Interface

| Name | Direction | Width | Description |
| :--- | :---: | :---: | :--- |
| `data_out_o` | Output | `DATA_WIDTH` | Read payload data to the consumer (oldest stored word, or `data_in_i` during empty fall-through). |
| `data_out_valid_o` | Output | `1` | Asserted when reset is inactive and valid data is present (non-empty, or empty with valid input during fall-through). |
| `data_out_ready_i` | Input | `1` | Consumer asserts high when ready to accept `data_out_o`. |

## Architecture

The `sync_fifo_top` module is organized into five main components:

1. **Pointer Registers (`wr_ptr`, `rd_ptr`):** Two `(ADDR_W + 1)`-bit registers updated on the rising clock edge and cleared asynchronously on `arst_ni`.
2. **Full / Empty & Address Decode:** Compares `wr_ptr` and `rd_ptr` to generate `empty` and `full` flags, derives the fall-through-empty condition (`ft_empty`), and extracts the lower `ADDR_W` address bits for memory access.
3. **Handshake & Bypass Control:** Generates `data_in_ready_o`, `data_out_valid_o`, the bypass flag (`byp`), and the write/read enables (`wr_en`, `rd_en`).
4. **Dual-Port Storage Array (`u_mem`):** `fifo_mem` instance providing synchronous writes and combinational FWFT reads.
5. **Output Multiplexer:** Selects `data_in_i` when `ft_empty` is active, and `mem_rd_data` otherwise.

<img src="./sync_fifo_top_microarchitecture_simple.svg" alt="Synchronous FIFO Microarchitecture">

### Submodule Instances

| Instance | Module | Parameters | Role |
| :--- | :--- | :--- | :--- |
| `u_mem` | `fifo_mem` | `DATA_WIDTH`, `ADDR_W` | `DEPTH x DATA_WIDTH` dual-port storage array (synchronous write on `clk_i`, combinational read). |

### Pointer & Flag Configuration

Occupancy is tracked without a separate counter register or count output port:

| Signal | Width / Type | Behavior |
| :--- | :---: | :--- |
| `wr_ptr` | `ADDR_W + 1` bits | Increments by 1 on accepted non-bypassed writes (`wr_en`); lower `ADDR_W` bits index write address. |
| `rd_ptr` | `ADDR_W + 1` bits | Increments by 1 on accepted reads from storage (`rd_en`); lower `ADDR_W` bits index read address. |
| `empty` | 1-bit flag | High when `wr_ptr` and `rd_ptr` are identical across all bits (same address and MSB wrap bit). |
| `full` | 1-bit flag | High when `wr_ptr` and `rd_ptr` share the same lower `ADDR_W` address bits but differ in the MSB wrap bit. |

## Functional Description

### Write Path

1. The producer presents `data_in_i` and asserts `data_in_valid_i`.
2. `data_in_ready_o` is high whenever reset is inactive and either the FIFO is not full or `data_out_ready_i` is high.
3. Unless an empty-FIFO bypass transfer completes directly to the consumer (`byp`), `wr_en` asserts and `u_mem` writes `data_in_i` at `wr_ptr[ADDR_W-1:0]` on the rising clock edge while `wr_ptr` increments by 1.

### Read Path

1. Whenever the FIFO is non-empty, `u_mem` continuously drives the oldest unread word at `rd_ptr[ADDR_W-1:0]` onto `data_out_o` (FWFT), and `data_out_valid_o` is high.
2. When the consumer asserts `data_out_ready_i`, `rd_en` asserts and `rd_ptr` increments by 1 on the rising clock edge, advancing `data_out_o` to the next entry.

### Fall-Through (Bypass) Mode

| Condition (`ALLOW_FALLTHROUGH`) | `empty` | `data_out_ready_i` | Behavior |
| :---: | :---: | :---: | :--- |
| `0` (Disabled) | `1` | Any | No bypass; `data_out_valid_o` stays low until a word is clocked into `u_mem`. |
| `1` (Enabled) | `1` | `1` | Zero-cycle pass-through: `data_out_o` forwards `data_in_i` and `data_out_valid_o` follows `data_in_valid_i`; `byp` suppresses `wr_en` and `rd_en` so `u_mem` and pointers do not change. |
| `1` (Enabled) | `1` | `0` | `data_out_o` forwards `data_in_i`, but because the consumer is stalled, `byp` is low and `u_mem` captures `data_in_i` on the rising clock edge. |
| `1` (Enabled) | `0` | Any | Fall-through is inactive (`ft_empty = 0`); `data_out_o` outputs the oldest stored word from `u_mem` to preserve FIFO ordering. |

### Simultaneous Read and Write When Full

1. When `full` is high and `data_out_ready_i` is high, `data_in_ready_o` asserts in the same cycle.
2. Because `u_mem` reads combinationally, the consumer samples the outgoing oldest word at the rising clock edge while `u_mem` simultaneously overwrites that slot with `data_in_i`.
3. Both `wr_ptr` and `rd_ptr` increment by 1 on the rising clock edge, keeping the FIFO full with zero data loss and no combinational loop (`data_out_valid_o` never depends on `data_in_ready_o`).

### Reset & Protection

- **Asynchronous Reset:** While `arst_ni` is low, `data_in_ready_o` and `data_out_valid_o` are immediately gated low, and `wr_ptr`/`rd_ptr` reset to zero.
- **Overflow Protection:** When `full` is high and `data_out_ready_i` is low, `data_in_ready_o` is low and writes are blocked.
- **Underflow Protection:** When `empty` is high (and not in an active fall-through transfer), `data_out_valid_o` is low and `rd_ptr` does not increment.

## Usage Example

```systemverilog
sync_fifo_top #(
    .DATA_WIDTH        (8),
    .ADDR_W            (4),
    .ALLOW_FALLTHROUGH (1'b0)
) u_sync_fifo (
    .clk_i            (clk_i),
    .arst_ni          (arst_ni),
    .data_in_i        (data_in_i),
    .data_in_valid_i  (data_in_valid_i),
    .data_in_ready_o  (data_in_ready_o),
    .data_out_o       (data_out_o),
    .data_out_valid_o (data_out_valid_o),
    .data_out_ready_i (data_out_ready_i)
);
```
