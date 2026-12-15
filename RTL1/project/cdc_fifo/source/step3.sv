// Step 3: the pointers are shared as Gray code (still single clock)
module fifo_step3 #(
    parameter int DATA_WIDTH = 8,
    parameter int ADDR_WIDTH = 2   // DEPTH = 2**ADDR_WIDTH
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
  typedef logic [ADDR_WIDTH:0] ptr_t;  // MSB is the wrap bit

  function automatic ptr_t bin2gray(input ptr_t bin);
    return bin ^ (bin >> 1);
  endfunction

  function automatic ptr_t gray2bin(input ptr_t gray);
    for (int i = 0; i <= ADDR_WIDTH; i++) gray2bin[i] = ^(gray >> i);
  endfunction

  logic [DATA_WIDTH-1:0] mem [DEPTH];

  ptr_t wr_bin, rd_bin;    // binary: used inside its own side
  ptr_t wr_gray, rd_gray;  // Gray: what the other side gets to see
  ptr_t wr_bin_next, rd_bin_next;
  ptr_t wr_seen, rd_seen;  // the other side's pointer, back in binary

  logic do_write, do_read;

  assign wr_bin_next = wr_bin + 1'b1;
  assign rd_bin_next = rd_bin + 1'b1;

  assign wr_seen = gray2bin(wr_gray);
  assign rd_seen = gray2bin(rd_gray);

  // Same expressions as step 2
  assign empty_o = (wr_seen == rd_bin);
  assign full_o  = (wr_bin[ADDR_WIDTH] != rd_seen[ADDR_WIDTH]) &&
                   (wr_bin[ADDR_WIDTH-1:0] == rd_seen[ADDR_WIDTH-1:0]);

  assign do_write = wr_en_i && !full_o;
  assign do_read  = rd_en_i && !empty_o;

  always_ff @(posedge clk_i) begin
    if (do_write) mem[wr_bin[ADDR_WIDTH-1:0]] <= wr_data_i;
  end

  always_ff @(posedge clk_i or negedge arst_ni) begin
    if (!arst_ni) begin
      wr_bin  <= '0;
      wr_gray <= '0;
    end else if (do_write) begin
      wr_bin  <= wr_bin_next;
      wr_gray <= bin2gray(wr_bin_next);
    end
  end

  always_ff @(posedge clk_i or negedge arst_ni) begin
    if (!arst_ni) begin
      rd_bin  <= '0;
      rd_gray <= '0;
    end else if (do_read) begin
      rd_bin  <= rd_bin_next;
      rd_gray <= bin2gray(rd_bin_next);
    end
  end

  assign rd_data_o = mem[rd_bin[ADDR_WIDTH-1:0]];

endmodule