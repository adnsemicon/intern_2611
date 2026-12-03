// Interface for the pointer-based synchronous FIFO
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

  // Testbench clocking block: drive 1 ns after the edge, sample just before it
  clocking cb @(posedge clk_i);
    default input #1step output #1;
    output data_in_i, data_in_valid_i, data_out_ready_i;
    input  data_in_ready_o, data_out_o, data_out_valid_o, count_o;
  endclocking

  modport DUT(
      input  clk_i, arst_ni, data_in_i, data_in_valid_i, data_out_ready_i,
      output data_in_ready_o, data_out_o, data_out_valid_o, count_o
  );

  modport TB(clocking cb, input clk_i, arst_ni);

  // Protocol assertions
  localparam int DEPTH = 1 << FIFO_SIZE;

  ap_count_range : assert property (@(posedge clk_i) disable iff (!arst_ni)
      count_o <= DEPTH);

  ap_full_not_ready : assert property (@(posedge clk_i) disable iff (!arst_ni)
      (count_o == DEPTH) |-> !data_in_ready_o);

  ap_not_empty_valid : assert property (@(posedge clk_i) disable iff (!arst_ni)
      (count_o != 0) |-> data_out_valid_o);

endinterface