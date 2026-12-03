# Synchronous FIFO: Specification and Architecture
## Author: Syeda Nura Nabiah (nabiah19@gmail.com)
## Module: fifo_sync.sv

###Pointer-based single-clock FIFO with valid/ready handshake 

## 1. Overview

This project is a synchronous FIFO (first-in, first-out buffer) written in SystemVerilog. One clock, `clk_i`, drives both the write side and the read side, so there is no clock-domain crossing. The design is **pointer-based**: it uses a write pointer and a read pointer, and it has no occupancy counter register. The number of stored words is available at `count_o`, but it is only the difference of the two pointers.

The design is verified in simulation with the Vivado simulator (xsim). A SystemVerilog interface (`fifo_if`) groups the FIFO signals for the testbench.

### 1.1 Goals

- Store words in order and return them in the same order.
- Use a valid/ready handshake on both sides.
- Allow a push and a pop in the same clock cycle.
- Report the number of stored words on `count_o`.
- Optionally pass data straight through when the FIFO is empty (fall-through).
- Stay pointer-based, with no counter register.

### 1.2 Non-goals

- No separate read and write clocks. This is not an asynchronous FIFO, so there are no Gray-coded pointers and no synchronizers.
- No almost-full or almost-empty flags (the outside logic can build them from `count_o`).
- No error reporting for overflow or underflow. Invalid transfers are simply ignored.

## 2. Specification

### 2.1 Parameters

| Parameter | Type | Default | Meaning |
|---|---|---|---|
| `FIFO_SIZE` | int | 4 | Address width. Depth is `DEPTH = 2^FIFO_SIZE` (16 by default). |
| `DATA_WIDTH` | int | 8 | Width of each data word in bits. |
| `ALLOW_FALLTHROUGH` | bit | 0 | When 1, data arriving at an empty FIFO is visible at the output in the same cycle. |

### 2.2 Ports

| Port | Direction | Width | Description |
|---|---|---|---|
| `arst_ni` | input | 1 | Active-low asynchronous reset. |
| `clk_i` | input | 1 | Clock. All state changes happen on the rising edge. |
| `data_in_i` | input | `DATA_WIDTH` | Write data (side A). |
| `data_in_valid_i` | input | 1 | The writer has data. |
| `data_in_ready_o` | output | 1 | The FIFO can accept data. |
| `data_out_o` | output | `DATA_WIDTH` | Read data (side B). |
| `data_out_valid_o` | output | 1 | The FIFO has data to give. |
| `data_out_ready_i` | input | 1 | The reader takes the data. |
| `count_o` | output | `FIFO_SIZE+1` | Number of words stored, from 0 to `DEPTH`. |

### 2.3 Functional requirements

1. **Reset.** When `arst_ni` is 0, `wptr` and `rptr` are cleared, so the FIFO is empty and `count_o` is 0.
2. **Push.** A word is accepted on a rising clock edge when `data_in_valid_i` and `data_in_ready_o` are both 1.
3. **Pop.** A word is removed on a rising clock edge when `data_out_valid_o` and `data_out_ready_i` are both 1.
4. **Ready.** `data_in_ready_o` is 1 whenever the FIFO is not full.
5. **Valid.** `data_out_valid_o` is 1 whenever the FIFO is not empty. With fall-through enabled, it is also 1 when the FIFO is empty and `data_in_valid_i` is 1.
6. **Order.** Words leave in the order they entered.
7. **Count.** `count_o` always equals `wptr - rptr`.
8. **Full push.** While the FIFO is full, `data_in_ready_o` is 0 and a push is ignored, even if a pop happens in the same cycle.
9. **Empty pop.** While the FIFO is empty (and not bypassing), `data_out_valid_o` is 0, so no pop can happen.

### 2.4 Handshake rules

- A transfer happens only when valid and ready are both 1 on the same rising clock edge.
- The writer may keep `data_in_valid_i` high while `data_in_ready_o` is low. The data is not accepted, and the writer must hold it until it is accepted.
- `data_out_o` is only meaningful while `data_out_valid_o` is 1.

### 2.5 Simultaneous push and pop

| FIFO state | Push and pop in the same cycle |
|---|---|
| Middle (not empty, not full) | Both happen. Both pointers advance, so `count_o` stays the same. |
| Empty, fall-through off | Only the push happens (there is nothing to pop). |
| Empty, fall-through on, reader ready | The word passes straight through. Neither pointer moves. |
| Empty, fall-through on, reader not ready | The word is stored, and it is also visible on the output. |
| Full | Only the pop happens. The push is blocked. |

### 2.6 Fall-through (bypass)

With `ALLOW_FALLTHROUGH = 1` and an empty FIFO, the input word skips the memory and drives the output directly. This removes one cycle of latency for words that arrive when the FIFO is empty. If the reader takes the word in the same cycle, the memory and the pointers are not touched. If the reader is not ready, the word is written to memory as usual and stays at the head.

The cost is a combinational path from `data_in_i` and `data_in_valid_i` to `data_out_o` and `data_out_valid_o`.

## 3. Architecture

### 3.1 Block diagram

----------------------------
![FIFO microarchitecture](sync_fifo_microarchitecture.svg)----------------------------

### 3.2 Main elements

| Element | Description |
|---|---|
| `mem[DEPTH]` | Array of `DEPTH` words of `DATA_WIDTH` bits. Written on the clock edge, read combinationally. |
| `wptr` | Write pointer, `FIFO_SIZE+1` bits. Points to the next slot to write. |
| `rptr` | Read pointer, `FIFO_SIZE+1` bits. Points to the oldest stored word. |
| `full`, `empty` | Flags computed only from `wptr` and `rptr`. |
| `bypass` | `ALLOW_FALLTHROUGH && empty`. Selects the fall-through path. |
| `do_push`, `do_pop` | Internal enables that decide when the pointers move and when memory is written. |

### 3.3 Pointers and the extra bit

Each pointer has one bit more than the address needs. The lower `FIFO_SIZE` bits are the address into `mem`. The extra MSB records how many times the pointer has wrapped around the memory.

```systemverilog
assign full  = (wptr[FIFO_SIZE] != rptr[FIFO_SIZE]) &&
               (wptr[FIFO_SIZE-1:0] == rptr[FIFO_SIZE-1:0]);
assign empty = (wptr == rptr);
```

- **Empty:** both pointers are fully equal.
- **Full:** both pointers point to the same slot, but the MSBs differ, so the write pointer is exactly one full lap ahead of the read pointer. The FIFO then holds `DEPTH` words.

Because the pointers have `FIFO_SIZE+1` bits, `wptr - rptr` is always between 0 and `DEPTH`, and `count_o` uses the same width.

### 3.4 Data path and control

```systemverilog
assign bypass           = ALLOW_FALLTHROUGH && empty;
assign data_in_ready_o  = !full;
assign data_out_valid_o = !empty || (bypass && data_in_valid_i);
assign data_out_o       = bypass ? data_in_i : mem[rptr[FIFO_SIZE-1:0]];

assign do_push = data_in_valid_i && data_in_ready_o && !(bypass && data_out_ready_i);
assign do_pop  = data_out_valid_o && data_out_ready_i && !empty;

assign count_o = wptr - rptr;
```

The `!(bypass && data_out_ready_i)` term in `do_push` keeps a word that was passed straight through from also being written to memory. Without it, the reader would receive the same word twice.

### 3.5 Sequential logic

On each rising edge of `clk_i`:

- If `do_push`: write `data_in_i` to `mem[wptr[FIFO_SIZE-1:0]]` and increment `wptr`.
- If `do_pop`: increment `rptr`.

The two actions are independent, so both can occur in the same cycle. The reset (`arst_ni`) is asynchronous and clears both pointers. The memory is not reset.

### 3.6 Why pointer-based

| | Pointer-based (this design) | Counter-based |
|---|---|---|
| Full / empty | Compare `wptr` and `rptr` | `count == DEPTH` / `count == 0` |
| Extra state | None | An up/down counter register |
| Push and pop together | No special case | The counter needs update logic for the "both" case |
| Occupancy | `wptr - rptr` (computed when needed) | Directly available |

The pointer-based form has less logic, and its structure is the same one used for asynchronous FIFOs, where Gray-coded pointers would be added.

### 3.7 Timing notes

- The memory is read combinationally, so `data_out_o` shows the head word with no extra cycle of read latency. On an FPGA this style usually maps to distributed RAM or registers instead of block RAM, which has a synchronous read.
- `data_in_ready_o` depends only on the pointers.
- With fall-through on, `data_out_o` and `data_out_valid_o` also depend on `data_in_i` and `data_in_valid_i`, which creates an input-to-output combinational path.
- `DEPTH` is a power of two by construction, because it is `2^FIFO_SIZE`.

## 4. Interface (`fifo_if`)

The SystemVerilog interface `fifo_if` bundles the FIFO signals so the testbench can drive and read them through one handle (`fif`). It takes `clk_i` and `arst_ni` as ports and declares:

- `data_in_i`, `data_in_valid_i`, `data_in_ready_o`
- `data_out_o`, `data_out_valid_o`, `data_out_ready_i`
- `count_o`

The RTL module itself keeps ordinary ports and does not depend on the interface. The two meet only in the testbench, where each DUT port is connected to the matching `fif.` signal. A fuller version of the interface can also hold a clocking block, modports and protocol assertions (count never above `DEPTH`, ready low when full, valid high when not empty), but the plain signal-only version is the simplest and works with the simple testbench.

## 5. Verification

### 5.1 Environment

- Simulator: Vivado simulator (xsim), run from a Makefile with `make simulate TOP=<testbench module>`.
- The testbench is the top module. The interface and the FIFO are instantiated inside it. The interface cannot be a top module on its own.
- The testbench drives inputs on the falling clock edge, and the FIFO samples them on the rising edge.

### 5.2 Directed tests (simple testbench)

| # | Test | Checks |
|---|---|---|
| 1 | After reset | `count_o` is 0 and `data_out_valid_o` is 0. |
| 2 | Push 5 words, then pop 5 | `count_o` is 5 after the pushes. The words come out in the same order. The FIFO is empty again. |
| 3 | Fill to full | `count_o` equals `DEPTH` and `data_in_ready_o` is 0. |
| 4 | Extra push while full | The push is ignored and `count_o` stays at `DEPTH`. |
| 5 | Drain | The words come out in order and `count_o` returns to 0. |
| 6 | Push and pop in the same cycle | `count_o` stays the same and the remaining words are in the correct order. |

The simple testbench uses `ALLOW_FALLTHROUGH = 0`.

### 5.3 Extended testbench

A larger testbench adds a queue-based reference model (scoreboard) that checks `count_o`, ready, valid and data order on every clock edge. It runs the directed tests plus random traffic phases (write-heavy, read-heavy, balanced and back-to-back) and can run with `ALLOW_FALLTHROUGH = 1` to cover the bypass mode.

## 6. Project layout and build

| Folder or file | Content |
|---|---|
| `source/` | RTL: `fifo_sync.sv` |
| interface folder | `fifo_if.sv` (added to the Makefile file list) |
| `testbench/` | Testbench: `fifo_tb.sv` |
| `Makefile` | Compiles every `.sv` in the listed folders with `xvlog -sv`, elaborates with `xelab`, and runs with `xsim`. |

Run command:

```
make simulate TOP=fifo_tb
```

The Makefile only compiles the folders listed in its `FILES` variable, so the interface folder must be listed there, ahead of the testbench folder.

## 7. Design decisions and limitations

- **Push on a full FIFO is blocked even when a pop happens in the same cycle.** This keeps `data_in_ready_o` dependent only on the pointers. If full-and-simultaneous push and pop should succeed, change `data_in_ready_o` to `!full || data_out_ready_i`. That adds a combinational path from `data_out_ready_i` to `data_in_ready_o`, and the full-related checks in the testbench would need to change with it.
- **Asynchronous reset.** `arst_ni` is asynchronous, but the FIFO itself is synchronous (one clock). A synchronous reset would change the `always_ff` sensitivity list to `posedge clk_i` only.
- **Fall-through is off by default** to avoid the input-to-output combinational path.
- **No overflow or underflow flags.** A push while full or a pop while empty is ignored.

## 8. Possible extensions

- Almost-full and almost-empty outputs, built from `count_o` with configurable thresholds.
- Allow a push on a full FIFO when a pop happens in the same cycle.
- Registered read data, so the memory can use block RAM.
- Overflow and underflow status flags.
- A synchronous-reset variant.