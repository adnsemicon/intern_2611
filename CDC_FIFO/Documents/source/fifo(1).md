

### Author: Asadul Akther (rafiasadul27@gmail.com)
### Source: `cdc_fifo.sv`

## Top IO

<img src="top.svg">

## Architecture

<img src="cdc_fifo.svg">

## Parameters

| Name | Type | Dimension | Default | Description |
|---|---|---|---|---|
| DATA_WIDTH | int | — | 8 | Width of the data bus |
| FIFO_SIZE | int | — | 4 | Log2 of the FIFO depth |
| ALLOW_FALLTHROUGH | int | — | 0 | Enables fall-through behavior when the FIFO is empty |

## Ports

| Name | Direction | Type | Dimension | Description |
|---|---|---|---|---|
| data_in_i | input | logic | [DATA_WIDTH-1:0] | Data input bus |
| data_in_valid_i | input | logic | — | Valid signal for input data |
| data_in_ready_o | output | logic | — | Ready signal for input data |
| data_in_arst_ni | input | logic | — | Asynchronous active-low reset for the input clock domain |
| data_in_clk_i | input | logic | — | Clock signal for the input/write domain |
| data_in_count_o | output | logic | [FIFO_SIZE:0] | Current occupancy estimate in the input clock domain |
| data_out_o | output | logic | [DATA_WIDTH-1:0] | Data output bus |
| data_out_valid_o | output | logic | — | Valid signal for output data |
| data_out_ready_i | input | logic | — | Ready signal for output data |
| data_out_arst_ni | input | logic | — | Asynchronous active-low reset for the output clock domain |
| data_out_clk_i | input | logic | — | Clock signal for the output/read domain |
| data_out_count_o | output | logic | [FIFO_SIZE:0] | Current occupancy estimate in the output clock domain |

## Description

### Purpose

The `cdc_fifo` module implements an asynchronous First-In, First-Out (FIFO) buffer. It transfers data between two independent clock domains that may operate at different frequencies and have no fixed phase relationship.

The input side uses `data_in_clk_i`, while the output side uses `data_out_clk_i`. The interfaces use VALID/READY handshaking to control data transfers.

### Use Case

The CDC FIFO is used to temporarily buffer data between two independent clock domains. It helps manage differences in data production and consumption rates while providing a mechanism for safely transferring data across clock-domain boundaries.

## Functional Overview

### FIFO Depth and Storage

The FIFO depth is determined by `FIFO_SIZE`:

```systemverilog
DEPTH = 2**FIFO_SIZE;
```

For the default configuration:

- `FIFO_SIZE = 4`
- FIFO depth = 16 entries
- `DATA_WIDTH = 8`
- Total storage capacity = 16 × 8 = 128 bits

The FIFO uses circular write and read pointers to access its storage.

- The write pointer is controlled by the input clock domain.
- The read pointer is controlled by the output clock domain.

Both pointers wrap around when they reach the end of the memory.

The pointer width is typically `FIFO_SIZE + 1` bits. The additional bit helps distinguish between full and empty conditions when the pointers wrap around.

### Clock-Domain Crossing (CDC)

The FIFO operates using two independent clocks:

- `data_in_clk_i` controls the write-side logic.
- `data_out_clk_i` controls the read-side logic.

Since these clocks are asynchronous to each other, directly transferring multi-bit binary pointers between the domains can cause clock-domain crossing problems.

To address this, asynchronous FIFO architectures commonly use Gray-coded pointers.

**Gray Code:**

Gray code is used because only one bit changes between consecutive pointer values. This reduces the possibility of receiving an incoherent multi-bit pointer value when sampling across clock domains.

**Synchronizer:**

The Gray-coded pointers are passed through synchronizer flip-flops before being used in the opposite clock domain.

- The write pointer is synchronized into the output/read clock domain.
- The read pointer is synchronized into the input/write clock domain.

Synchronizer stages reduce the probability of metastability propagating into the receiving logic.

### Input Handshake (Push)

A write, or push, occurs on the rising edge of `data_in_clk_i` when both input handshake signals are asserted:

```systemverilog
push_fire = data_in_valid_i && data_in_ready_o;
```

When a push occurs:

1. The input data `data_in_i` is written into the FIFO storage.
2. The write pointer advances.
3. The updated write pointer is converted to Gray code and made available for synchronization into the output clock domain.

If `data_in_ready_o` is low, the FIFO cannot accept another input entry.

### Output Handshake (Pop)

A read, or pop, occurs on the rising edge of `data_out_clk_i` when both output handshake signals are asserted:

```systemverilog
pop_fire = data_out_valid_o && data_out_ready_i;
```

When a pop occurs:

1. The oldest available data entry is consumed.
2. The read pointer advances.
3. The updated read pointer is converted to Gray code and made available for synchronization into the input clock domain.

If `data_out_valid_o` is low, there is no valid data available for the consumer.

### Full and Empty Conditions

The FIFO uses synchronized pointer information to determine whether it can accept new data or provide existing data.

**Full Condition:**

The write side determines whether the FIFO is full by comparing its next write pointer against the synchronized read pointer.

When the FIFO is full:

```systemverilog
data_in_ready_o = 1'b0;
```

This prevents new data from overwriting unread entries.

**Empty Condition:**

The read side determines whether the FIFO is empty by comparing its next read pointer against the synchronized write pointer.

When the FIFO is empty:

```systemverilog
data_out_valid_o = 1'b0;
```

This prevents the consumer from reading invalid data.

In a typical Gray-pointer asynchronous FIFO, full and empty detection is performed using Gray-coded pointer comparisons.

### Fall-Through Behavior

`ALLOW_FALLTHROUGH` controls the behavior when the FIFO is empty.

- `ALLOW_FALLTHROUGH = 0`: Input data is not directly bypassed to the output when the FIFO is empty. Data follows the normal FIFO storage and read-control path.
- `ALLOW_FALLTHROUGH = 1`: The design may allow input data to bypass the FIFO storage and appear directly at the output when the FIFO is empty, subject to the implementation's handshake and clock-domain control logic.

For an asynchronous FIFO, fall-through behavior requires careful handling because the input and output interfaces operate on different clocks. The exact bypass behavior and latency depend on the RTL implementation.

### Occupancy Count

The FIFO provides two occupancy outputs:

**Input Domain Count:**

`data_in_count_o` reports the current occupancy estimate from the input/write clock domain.

It is calculated using the local write pointer and the synchronized read pointer.

**Output Domain Count:**

`data_out_count_o` reports the current occupancy estimate from the output/read clock domain.

It is calculated using the synchronized write pointer and the local read pointer.

Both outputs have a width of `FIFO_SIZE + 1` bits so they can represent values from zero through the FIFO depth, inclusive.

Since pointer information must pass through synchronizer stages, the two occupancy counts may temporarily differ. Each count represents the occupancy estimate available in its respective clock domain.

### Reset

The FIFO has two separate active-low asynchronous reset inputs:

- `data_in_arst_ni` resets the input/write clock-domain control logic.
- `data_out_arst_ni` resets the output/read clock-domain control logic.

Reset initializes the FIFO control state, including the read and write pointers, so the FIFO starts in an empty state.

The storage array itself does not necessarily need to be cleared because its contents are considered invalid while the FIFO is empty.

Reset deassertion must be handled carefully in each clock domain. A common implementation practice is to synchronize reset release independently to the corresponding clock domains.

## Interface Handshake Summary

| Operation | Condition | Clock Domain | Effect |
|---|---|---|---|
| Push | `data_in_valid_i && data_in_ready_o` | Input (`data_in_clk_i`) | Store input data and advance the write pointer |
| Pop | `data_out_valid_o && data_out_ready_i` | Output (`data_out_clk_i`) | Consume the oldest entry and advance the read pointer |
| No Push | Input handshake is not accepted | Input (`data_in_clk_i`) | Hold the write pointer |
| No Pop | Output handshake is not accepted | Output (`data_out_clk_i`) | Hold the read pointer |
| Push + Pop | Both handshakes are accepted | Independent clock domains | Write and read operations can proceed independently |
