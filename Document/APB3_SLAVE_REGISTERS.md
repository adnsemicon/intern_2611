# APB3 Slave Registers

| Register | Address | Reset Value | Type | Description |
| :--- | :--- | :--- | :--- | :--- |
| CTRL | 0x0 | 0x0000 | RW | Control register for APB3 slave FIFO operation. |
| STAT | 0x1 | 0x0000 | RO | Status register for CDC FIFO entry counts. |
| DOUT | 0x2 | 0x0000 | WO | Output data register for writing to the output CDC FIFO. |
| DIN | 0x3 | 0x0000 | RO | Input data register for reading from the input CDC FIFO. |

## CTRL Register

The CTRL register controls flush operation for the 100 MHz APB3 slave interface (16-bit registers, `DW = 16`, 2-bit word address `AW = 2`) and its two depth-4 CDC FIFOs (output FIFO through a 133 MHz loopback to the input FIFO). Unused bits follow WARL (Write Any Read Legal) behavior: writes are accepted and reads always return 0.

| Bit | Name | Reset Value | Description |
| :--- | :--- | :--- | :--- |
| 0 | FLUSH | 0x0 | Flush both CDC FIFOs (level-sensitive RW; 1: flush asserted, 0: cleared). |
| 15:1 | Reserved | 0x0 | Reserved for future use (WARL: writes accepted, always reads 0). |

## STAT Register

The STAT register reports the entry counts for both depth-4 CDC FIFOs and their combined total. Unused bits follow WARL behavior and always read 0.

| Bit | Name | Reset Value | Description |
| :--- | :--- | :--- | :--- |
| 3:0 | COUNT | 0x0 | Total number of entries in both CDC FIFOs (`COUNT_IN + COUNT_OUT`, range 0-8). |
| 6:4 | COUNT_OUT | 0x0 | Number of entries in the output CDC FIFO (depth 4, range 0-4). |
| 9:7 | COUNT_IN | 0x0 | Number of entries in the input CDC FIFO (depth 4, range 0-4). |
| 15:10 | Reserved | 0x0 | Reserved for future use (WARL: always reads 0). |

## DOUT Register

The DOUT register accepts 16-bit data (`DW = 16`) written to the output CDC FIFO for transfer through the 133 MHz loopback path.

| Bit | Name | Reset Value | Description |
| :--- | :--- | :--- | :--- |
| 15:0 | DATA_OUT | 0x0 | Data to be written to the output CDC FIFO (16-bit, write-only). |

## DIN Register

The DIN register provides 16-bit data (`DW = 16`) read from the input CDC FIFO after returning from the 133 MHz loopback path.

| Bit | Name | Reset Value | Description |
| :--- | :--- | :--- | :--- |
| 15:0 | DATA_IN | 0x0 | Data read from the input CDC FIFO (16-bit, read-only). |
