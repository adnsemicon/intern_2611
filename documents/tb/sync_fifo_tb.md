# Synchronous FIFO Testbench (`sync_fifo_tb`)

## Document Information

| Item | Description |
| :--- | :--- |
| Testbench | `sync_fifo_tb` (`testbench/sync_fifo_tb.sv` + `testbench/sync_fifo_tb/tc1_*.sv`..`tc6_*.sv`) |
| DUT | `sync_fifo_top` (`source/sync_fifo_top.sv`) |
| Verification Level | Module-level directed verification |
| Language | SystemVerilog (IEEE 1800-2017) |
| Verification Style | Self-checking task-based testbench (`check()`, `report_tc()`) |

---

## Target DUT

The testbench verifies [`sync_fifo_top`](../src/sync_fifo.md) configured with `DATA_WIDTH = 8` and `ADDR_W = 4` (`DEPTH = 16`):
- **No count block:** Occupancy is tracked solely by `(ADDR_W + 1)`-bit `wr_ptr` and `rd_ptr`.
- **Empty bypass (`ALLOW_FALLTHROUGH`):** `ALLOW_FALLTHROUGH = 0` gives 1-cycle registered latency from empty; `ALLOW_FALLTHROUGH = 1` enables zero-cycle empty bypass.
- **Full simultaneous R/W:** When full and `data_out_ready_i = 1`, `data_in_ready_o = 1` accepts a same-cycle write while reading the oldest entry.

---

## Test Environment

- **DUT Instances:** `u_dut` (`ALLOW_FALLTHROUGH = 1'b0`) and `u_dut_ft` (`ALLOW_FALLTHROUGH = 1'b1`), sharing common stimulus inputs (`clk_i`, `arst_ni`, `data_in_i`, `data_in_valid_i`, `data_out_ready_i`).
- **Interface:** `sync_fifo_if` (`fifo_if`) bound to `u_dut` signals.
- **Clock & Reset:** `100 MHz` (`CLK_PERIOD = 10.0ns`) gated clock starting after initial reset (`apply_reset(); #10; start_clock();`).
- **Waveforms & Dispatch:** Dumps VCD waveforms to `dump.vcd`; selects tests via `+TEST=<all|tc1|tc2|tc3|tc4|tc5|tc6>`.
- **Checking:** `check(cond, msg)` increments `error_count` on mismatch (prints up to 20 `$error` messages), and `report_tc(tc_name)` prints per-TC `PASS` / `FAIL`.

---

## Helper Tasks

| Task | Purpose |
| :--- | :--- |
| `check(cond, msg)` | Asserts `cond` and increments `error_count` on failure |
| `expect_empty(msg)` | Verifies `data_in_ready_o === 1'b1` and `data_out_valid_o === 1'b0` |
| `expect_full(msg)` | Verifies `data_in_ready_o === 1'b0` and `data_out_valid_o === 1'b1` |
| `report_tc(tc_name)` | Prints `[tc_name] PASS` or `FAIL` and updates `tc_errors` |
| `apply_reset()` | Drives `arst_ni = 0` and clears stimulus before clock start |
| `start_clock()` | Sets `clk_en = 1'b1` to start `clk_i` toggling |
| `clear_stimulus()` | Deasserts `data_in_valid_i`, `data_out_ready_i`, and `data_in_i` |
| `reset_dut()` | Pulses `arst_ni` low for 2 clock edges and releases cleanly |
| `write_word(data)` | Drives a single valid write handshake |
| `read_word(data)` | Accepts a single valid read handshake and returns `data_out_o` |
| `fill(n, start)` | Writes `n` incrementing words starting at `start` |
| `drain(n, start, msg)` | Reads `n` words and checks each against `start + i` |
| `write_read(data, msg)` | Writes one word, reads it back, and checks equality |

---

## Test Cases

### TC1 — Reset (`testbench/sync_fifo_tb/tc1_reset.sv`)

#### Objective
Verify asynchronous active-low reset clears the FIFO immediately and suppresses handshakes while asserted.

#### Steps
1. Reset DUT and write 4 words (`8'hA0`..`8'hA3`).
2. Assert `arst_ni = 0` between clock edges (`#3ns`).
3. Hold `arst_ni = 0` for 3 cycles while driving `data_in_valid_i = 1` (`8'hDE`) and `data_out_ready_i = 1`.
4. Release `arst_ni = 1` and run `write_read(8'h5C)`.

#### Pass Criteria

| Check | Expected Result |
| :--- | :--- |
| Async reset assertion | `data_in_ready_o === 0` and `data_out_valid_o === 0` immediately |
| During reset | `data_in_ready_o === 0` and `data_out_valid_o === 0` for all 3 cycles |
| Post-reset state | `expect_empty` passes and `8'h5C` reads back cleanly |

---

### TC2 — Overflow (`testbench/sync_fifo_tb/tc2_overflow.sv`)

#### Objective
Verify full backpressure blocks writes when `data_out_ready_i = 0` and preserves stored entries.

#### Steps
1. Reset DUT and `fill(DEPTH, 8'h10)`.
2. Hold `data_in_valid_i = 1` with `8'hF0`..`8'hF4` for 5 clock cycles while `data_out_ready_i = 0`.
3. Drain all `DEPTH` entries and check empty state.

#### Pass Criteria

| Check | Expected Result |
| :--- | :--- |
| After fill | `expect_full` passes (`data_in_ready_o === 0`, `data_out_valid_o === 1`) |
| During overflow attempt | `data_in_ready_o === 0` and `data_out_o === 8'h10` |
| Full drain | All 16 words (`8'h10`..`8'h1F`) read in order, then `expect_empty` passes |

---

### TC3 — Underflow (`testbench/sync_fifo_tb/tc3_underflow.sv`)

#### Objective
Verify reading an empty FIFO keeps `data_out_valid_o = 0` without corrupting pointers.

#### Steps
1. Reset DUT and hold `data_out_ready_i = 1` for 5 cycles while empty.
2. Fill and drain 4 words (`8'h40`..`8'h43`), then hold `data_out_ready_i = 1` for 5 more cycles.
3. Run `write_read(8'h7E)`.

#### Pass Criteria

| Check | Expected Result |
| :--- | :--- |
| Empty read cycles | `expect_empty` holds on every cycle before and after fill/drain |
| Post-underflow transfer | `8'h7E` writes and reads back cleanly |

---

### TC4 — Fall-Through vs Non-Fall-Through (`testbench/sync_fifo_tb/tc4_fallthrough.sv`)

#### Objective
Compare `ALLOW_FALLTHROUGH = 0` (`u_dut`) against `ALLOW_FALLTHROUGH = 1` (`u_dut_ft`) for empty bypass, stalled capture, and non-empty ordering.

#### Steps
1. **(4a)** On empty DUTs, drive `data_in_i = 8'hA5`, `data_in_valid_i = 1`, `data_out_ready_i = 1`, clock once, then drain `u_dut`.
2. **(4b)** On empty `u_dut_ft`, drive `data_in_i = 8'h3C`, `data_in_valid_i = 1`, `data_out_ready_i = 0`, clock once, then drain `u_dut_ft`.
3. **(4c)** Write `8'h11` into `u_dut_ft`, then drive `data_in_i = 8'h22`, `data_in_valid_i = 1`, `data_out_ready_i = 1`, clock once, and drain `8'h22`.

#### Pass Criteria

| Check | Expected Result |
| :--- | :--- |
| 4a (`u_dut` vs `u_dut_ft`) | `u_dut` keeps `data_out_valid_o === 0` and stores `8'hA5`; `u_dut_ft` outputs `8'hA5` same-cycle and stays empty after `posedge clk_i` |
| 4b (`u_dut_ft` capture) | `8'h3C` is visible combinationally, captured on `posedge clk_i`, and drained cleanly |
| 4c (`u_dut_ft` non-empty) | Queued head `8'h11` outputs first (no bypass), then `8'h22` advances and drains |

---

### TC5 — Full Simultaneous Read + Write (`testbench/sync_fifo_tb/tc5_full_sim_rw.sv`)

#### Objective
Verify a full FIFO accepts simultaneous read and write when `data_out_ready_i = 1`.

#### Steps
1. Reset DUT and `fill(DEPTH, 8'h80)`.
2. For 3 consecutive cycles, drive `data_in_i = 8'hC0 + k`, `data_in_valid_i = 1`, and `data_out_ready_i = 1`.
3. Deassert inputs, check full state, and drain `8'h83`..`8'h8F` followed by `8'hC0`..`8'hC2`.

#### Pass Criteria

| Check | Expected Result |
| :--- | :--- |
| Simultaneous R/W cycles | `data_in_ready_o === 1` and `data_out_valid_o === 1`; `8'h80`..`8'h82` pop while `8'h81`..`8'h83` become head |
| Post-transfer state | `expect_full` passes; draining yields `8'h83`..`8'h8F` then `8'hC0`..`8'hC2`, then `expect_empty` passes |

---

### TC6 — Pointer Wrap-Around (`testbench/sync_fifo_tb/tc6_wrap_around.sv`)

#### Objective
Verify pointer-based `full`/`empty` detection (no count block) across address and MSB wrap-around boundaries.

#### Steps
1. Reset DUT, then fill and drain 10 words (`8'h00`..`8'h09`) to advance pointers to a non-zero offset.
2. Fill `DEPTH` words (`8'h20`..`8'h2F`) across the address wrap boundary and drain them.
3. Fill 4 words (`8'h50`..`8'h53`), stream `3 * DEPTH` simultaneous reads/writes (`8'h54`..), and drain the remaining 4 words.

#### Pass Criteria

| Check | Expected Result |
| :--- | :--- |
| Wrapped fill/drain | `expect_full`, `drain`, and `expect_empty` pass at non-zero pointer offset |
| Continuous streaming | All `3 * DEPTH` streamed words and 4 tail words match in exact order, ending with `expect_empty` |

---

## Expected Result

```text
=== Synchronous FIFO Verification (DW=8 DEPTH=16 TEST=all) ===
[TC1: Reset] PASS
[TC2: Overflow] PASS
[TC3: Underflow] PASS
[TC4: Fall-Through vs Non-Fall-Through] PASS
[TC5: Full Simultaneous R/W] PASS
[TC6: Pointer Wrap-Around] PASS
Final Status : ALL TESTS PASSED
```

---

## Run Command

```sh
# Clean, compile, elaborate, and run all tests (TC1-TC6)
make all

# Run a single test case (tc1..tc6)
make run TEST=tc4
```
