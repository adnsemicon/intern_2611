`timescale 1ns / 1ps

interface fifo_if #(
    parameter int FIFO_SIZE  = 4,
    parameter int DATA_WIDTH = 8
) (
    input logic clk_i,
    input logic arst_ni
);

  // Side A: write / push
  logic [DATA_WIDTH-1:0] data_in_i;
  logic                  data_in_valid_i;
  logic                  data_in_ready_o;

  // Side B: read / pop
  logic [DATA_WIDTH-1:0] data_out_o;
  logic                  data_out_valid_o;
  logic                  data_out_ready_i;

  logic [FIFO_SIZE:0]    count_o;

endinterface