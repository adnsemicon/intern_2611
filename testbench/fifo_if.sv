`timescale 1ns/1ps

interface fifo_if #(
    parameter int FIFO_SIZE  = 3,
    parameter int DATA_WIDTH = 32
)(
    input logic clk_i,
    input logic arst_ni
);

    // Write signals
    logic [DATA_WIDTH-1:0] data_in_i;
    logic                  data_in_valid_i;
    logic                  data_in_ready_o;

    // Read signals
    logic [DATA_WIDTH-1:0] data_out_o;
    logic                  data_out_valid_o;
    logic                  data_out_ready_i;

    // Occupancy
    logic [FIFO_SIZE:0]    count_o;

    // Writer modport
    modport writer (
        input  clk_i, arst_ni, data_in_ready_o, count_o,
        output data_in_i, data_in_valid_i
    );

    // Reader modport
    modport reader (
        input  clk_i, arst_ni, data_out_o, data_out_valid_o, count_o,
        output data_out_ready_i
    );

    // Monitor modport
    modport monitor (
        input clk_i, arst_ni,
              data_in_i, data_in_valid_i, data_in_ready_o,
              data_out_o, data_out_valid_o, data_out_ready_i,
              count_o
    );

endinterface
