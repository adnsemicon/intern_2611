interface fifo_if #(
    parameter int WIDTH = 32,
    parameter int DEPTH = 8
)(
    input logic clk,
    input logic rst_n
);

    // Write signals
    logic [WIDTH-1:0] din;
    logic             wr_en;
    logic             wr_ready;
    logic             full;

    // Read signals
    logic [WIDTH-1:0] dout;
    logic             rd_en;
    logic             rd_valid;
    logic             empty;

    // Writer modport
    modport writer (
        input  clk, rst_n, wr_ready, full,
        output din, wr_en
    );

    // Reader modport
    modport reader (
        input  clk, rst_n, dout, rd_valid, empty,
        output rd_en
    );

    // Monitor modport
    modport monitor (
        input clk, rst_n,
              din, wr_en, wr_ready, full,
              dout, rd_en, rd_valid, empty
    );

endinterface