interface fifo_if #(parameter WIDTH = 32, DEPTH = 8) (input logic clk, rst_n);
  logic [WIDTH-1:0] din;
  logic             wr_en;
  logic             full;
  logic [WIDTH-1:0] dout;
  logic             rd_en;
  logic             empty;

  modport writer (input clk, rst_n, full, output din, wr_en);
  modport reader (input clk, rst_n, dout, empty, output rd_en);
endinterface