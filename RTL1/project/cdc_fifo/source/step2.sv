// Step 2: extra wrap bit for full and empty (still single clock)
module fifo_step2 #(
    parameter int DATA_WIDTH = 8,
    parameter int ADDR_WIDTH = 2   // DEPTH = 2**ADDR_WIDTH, ADDR_WIDTH >= 1
) (
    input  logic                  clk_i,
    input  logic                  arst_ni,

    input  logic                  wr_en_i,
    input  logic [DATA_WIDTH-1:0] wr_data_i,
    output logic                  full_o,

    input  logic                  rd_en_i,
    output logic [DATA_WIDTH-1:0] rd_data_o,
    output logic                  empty_o
);

  localparam int DEPTH = 2 ** ADDR_WIDTH;

  logic [DATA_WIDTH-1:0] mem [DEPTH];

  // MSB is the wrap bit, the lower bits are the memory address
  logic [ADDR_WIDTH:0] wr_ptr;
  logic [ADDR_WIDTH:0] rd_ptr;

  logic do_write;
  logic do_read;

  // Empty: same address, same lap
  assign empty_o = (wr_ptr == rd_ptr);

  // Full: same address, writer is one lap ahead
  assign full_o = (wr_ptr[ADDR_WIDTH] != rd_ptr[ADDR_WIDTH]) &&
                  (wr_ptr[ADDR_WIDTH-1:0] == rd_ptr[ADDR_WIDTH-1:0]);

  // Ignore writes when full and reads when empty
  assign do_write = wr_en_i && !full_o;
  assign do_read  = rd_en_i && !empty_o;

  always_ff @(posedge clk_i) begin
    if (do_write) mem[wr_ptr[ADDR_WIDTH-1:0]] <= wr_data_i;
  end

  always_ff @(posedge clk_i or negedge arst_ni) begin
    if (!arst_ni) wr_ptr <= '0;
    else if (do_write) wr_ptr <= wr_ptr + 1'b1;
  end

  always_ff @(posedge clk_i or negedge arst_ni) begin
    if (!arst_ni) rd_ptr <= '0;
    else if (do_read) rd_ptr <= rd_ptr + 1'b1;
  end

  assign rd_data_o = mem[rd_ptr[ADDR_WIDTH-1:0]];

endmodule