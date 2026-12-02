`timescale 1ns / 1ps

interface sync_fifo_if #(
    parameter int DATA_WIDTH = 8,
    parameter int FIFO_SIZE  = 4
) (
    input logic clk_i
);
    // Asynchronous Active-Low Reset
    logic                  arst_ni;

    // Write Domain Signals (Producer -> FIFO)
    logic [DATA_WIDTH-1:0] data_in_i;
    logic                  data_in_valid_i;
    logic                  data_in_ready_o;

    // Read Domain Signals (FIFO -> Consumer)
    logic [DATA_WIDTH-1:0] data_out_o;
    logic                  data_out_valid_o;
    logic                  data_out_ready_i;

    // Occupancy Counter
    logic [FIFO_SIZE:0]    count_o;

endinterface
