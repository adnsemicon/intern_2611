`timescale 1ns / 1ps

module fifo_sync #(
    parameter int FIFO_SIZE         = 4,  // depth = 2^FIFO_SIZE
    parameter int DATA_WIDTH        = 8,
    parameter bit ALLOW_FALLTHROUGH = 0   // bypass when empty
) (
    input logic arst_ni,  // active-low async reset
    input logic clk_i,

    // Side A: write / push
    input  logic [DATA_WIDTH-1:0] data_in_i,
    input  logic                  data_in_valid_i,
    output logic                  data_in_ready_o,

    // Side B: read / pop
    output logic [DATA_WIDTH-1:0] data_out_o,
    output logic                  data_out_valid_o,
    input  logic                  data_out_ready_i,

    output logic [FIFO_SIZE:0] count_o  // wptr - rptr (wires, not a register)
);

  localparam int DEPTH = 1 << FIFO_SIZE;

  logic [DATA_WIDTH-1:0] mem[DEPTH];
  logic [FIFO_SIZE:0]    wptr, rptr;  // extra MSB for full/empty

  logic full, empty, bypass, do_push, do_pop;

  // FULL: same slot, MSBs differ (write pointer wrapped once more)
  assign full  = (wptr[FIFO_SIZE] != rptr[FIFO_SIZE]) &&
                 (wptr[FIFO_SIZE-1:0] == rptr[FIFO_SIZE-1:0]);
  // EMPTY: pointers fully equal
  assign empty = (wptr == rptr);

  assign bypass = ALLOW_FALLTHROUGH && empty;

  // Side A
  assign data_in_ready_o = !full;

  // Side B
  assign data_out_valid_o = !empty || (bypass && data_in_valid_i);
  assign data_out_o       = bypass ? data_in_i : mem[rptr[FIFO_SIZE-1:0]];

  // Transfers
  assign do_push = data_in_valid_i && data_in_ready_o && !(bypass && data_out_ready_i);
  assign do_pop  = data_out_valid_o && data_out_ready_i && !empty;

  assign count_o = wptr - rptr;

  always_ff @(posedge clk_i or negedge arst_ni) begin
    if (!arst_ni) begin
      wptr <= '0;
      rptr <= '0;
    end else begin
      if (do_push) begin
        mem[wptr[FIFO_SIZE-1:0]] <= data_in_i;
        wptr <= wptr + 1'b1;
      end
      if (do_pop) begin
        rptr <= rptr + 1'b1;
      end
    end
  end

endmodule