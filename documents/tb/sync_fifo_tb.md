# Synchronous FIFO Verification Plan (`sync_fifo_tb`)

---

## 1. Document Information

| Item | Description |
| :--- | :--- |
| DUT Name | `sync_fifo_top` |
| Design Type | Parameterized Synchronous FWFT FIFO (Valid/Ready) |
| Top Testbench | `sync_fifo_tb` (`testbench/sync_fifo_tb.sv`) |
| Interface | `sync_fifo_if` (`interface/sync_fifo_if.sv`) |
| Simulator | AMD Vivado `xsim` (`xvlog` / `xelab` / `xsim`) |
| DUT Configuration in TB | `DATA_WIDTH = 8`, `FIFO_SIZE = 4` (`DEPTH = 16`) |
| Plusargs | `+TEST=<all\|tc1..tc5>`, `+INJECT=<0..10>` |

---

## 2. Verification Architecture

`sync_fifo_tb` is a beginner-friendly, self-checking SystemVerilog testbench implementing five task-based test cases (**TC1–TC5**) and ten negative-test error injection hooks (`+INJECT=1..10`). It drives the DUT using modular tasks (`reset_dut()`, `write_word()`, `read_word()`), validates outputs via `check_data()`, `check_count()`, and `check_flag()` against a clean `ref_q` scoreboard, binds signals through `sync_fifo_if`, and dumps VCD waveforms to `dump.vcd`.

```mermaid
flowchart TD
    TB["sync_fifo_tb (+TEST, +INJECT)"] -->|"reset_dut / write_word / read_word"| DUT["sync_fifo_top (u_dut)"]
    DUT -->|"Outputs & count_o"| CHK["check_data / check_count / check_flag (ref_q)"]
    INJ["Error Injector (+INJECT=1..10)"] -->|"Corrupts Expected Model"| CHK
    DUT -->|"Passively Bound"| IF["sync_fifo_if (fifo_if)"]
    CHK --> SUMMARY["TC1-TC5 Summary Report"]
```

---

## 3. Test Cases

| TC | Name | Stimulus & Coverage | Expected Outcome |
| :---: | :--- | :--- | :--- |
| **TC1** | **Reset** | Fill 5 words (`count > 0`), assert `arst_ni = 0` asynchronously between clock edges, hold 3 cycles with `valid`/`ready` driven, release reset, then write & read a fresh word. | `ready=0`, `valid=0`, `count_o=0` immediately after pulse (before clock edge) and throughout reset; no handshake occurs during reset; `ready=1, valid=0, count_o=0` on release; fresh word reads back cleanly without exposing stale data. |
| **TC2** | **Overflow** | Fill 16 entries with `data_out_ready_i = 0`, then keep `data_in_valid_i = 1` with new overflow data for 5 cycles, then drain all entries. | `ready=0` and `count_o=16` stay locked; head and stored entries stay intact; draining returns exact first 16 words in order. |
| **TC3** | **Underflow** | Hold `data_out_ready_i = 1` while empty for 5 cycles; repeat after filling 4 words and draining to empty; then write & read back a word. | `valid=0` and `count_o=0` remain stable; no negative/wrapped count or `rd_ptr` drift; subsequent write reads back as the first word. |
| **TC4** | **Simultaneous R/W at Boundaries** | **(a)** At full (`16`): assert `valid` & `ready` together, then hold `valid` 1 more cycle and drain; **(b)** At empty (`0`): write with `ready=1`; **(c)** At `count=1` and `count=15`: simultaneous write & read. | **(a)** Write rejected (`ready=0`), pop accepted (`16→15`), delayed write accepted next cycle with zero loss/duplication; **(b)** No same-cycle bypass, `valid` rises 1 cycle later with correct word; **(c)** `count_o` stays invariant and `data_out_o` advances to the next word. |
| **TC5** | **Pointer Wrap-Around** | Targeted wraps (`15→0`) near-empty and near-full, plus sequential random traffic (`4,500` cycles across producer-heavy `80/35`, consumer-heavy `35/80`, and balanced `65/65` phases). | Scoreboard `ref_q` matches every word in order; `count_o`, `data_in_ready_o`, and `data_out_valid_o` match the model across every cycle and wrap-bit toggle. |

---

## 4. Error Injection Matrix (Negative Testing)

Passing `+INJECT=<id>` corrupts the **expected** side (model or scoreboard) to confirm the testbench catches every failure mode:

| ID | Injected Change to Expected | Applies to | Checker That Fires |
| :---: | :--- | :---: | :--- |
| **1** | Expected `count_o` off by `+1` | TC2, TC4, TC5 | `count_o` check |
| **2** | Expected pop data corrupted (XOR `8'h01`) | TC2, TC5 | Data scoreboard |
| **3** | Expect `ready=1` while full | TC2 | Ready / full check |
| **4** | Expect `valid=1` while empty | TC3 | Valid / empty check |
| **5** | Expect overflow write accepted (model pushes it) | TC2 | Data and `count_o` checks |
| **6** | Expect underflow read decrements count / pops word | TC3 | `count_o` and pop checks |
| **7** | Expect write accepted in same cycle as pop at full | TC4a | Ready and `count_o` checks |
| **8** | Expect same-cycle bypass at empty (`valid=1` early) | TC4b | Valid timing check |
| **9** | Expect `count_o` non-zero after reset | TC1 | Reset check |
| **10** | Skip a model pop (queue goes out of sync) | TC5 | Data scoreboard & `count_o` |

---

## 5. How to Run

### Vivado Simulation
```sh
xvlog -sv interface/sync_fifo_if.sv source/fifo_reg.sv source/fifo_mem.sv source/sync_fifo_top.sv testbench/sync_fifo_tb.sv
xelab sync_fifo_tb -s snap_sync_fifo_tb -debug all

# Normal pass run (all TCs)
xsim snap_sync_fifo_tb -testplusarg INJECT=0 -runall

# Negative test example (ID 7 in TC4)
xsim snap_sync_fifo_tb -testplusarg TEST=tc4 -testplusarg INJECT=7 -runall
```
