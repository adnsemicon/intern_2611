module cdc_fifo #(
    parameter int ELEM_WIDTH       = 8,     
    parameter int FIFO_SIZE        = 2,     
    parameter bit FIRST_FF_POSEDGE = 1'b0
) (
    // Asynchronous active low reset, shared by both clock domains
    input logic arst_ni,

    // Input (write) side
    input  logic [ELEM_WIDTH-1:0] elem_in_i,
    input  logic                  elem_in_clk_i,
    input  logic                  elem_in_valid_i,
    output logic                  elem_in_ready_o,
    // Number of elements seen from the input clock domain (can read high, never low)
    output logic [FIFO_SIZE:0]    elem_in_count_o,

    // Output (read) side
    output logic [ELEM_WIDTH-1:0] elem_out_o,
    input  logic                  elem_out_clk_i,
    output logic                  elem_out_valid_o,
    input  logic                  elem_out_ready_i,
    // Number of elements seen from the output clock domain (can read low, never high)
    output logic [FIFO_SIZE:0]    elem_out_count_o
);

  //////////////////////////////////////////////////////////////////////////////////////////////////
  //-DECLARATIONS
  //////////////////////////////////////////////////////////////////////////////////////////////////

  localparam int DEPTH = 2 ** FIFO_SIZE;

  initial begin
    if (FIFO_SIZE < 1) $fatal(1, "%m: FIFO_SIZE must be at least 1");
  end

  typedef logic [FIFO_SIZE:0] ptr_t;  // MSB is the wrap bit

  function automatic ptr_t bin2gray(input ptr_t bin);
    return bin ^ (bin >> 1);
  endfunction

  function automatic ptr_t gray2bin(input ptr_t gray);
    for (int i = 0; i <= FIFO_SIZE; i++) gray2bin[i] = ^(gray >> i);
  endfunction

  logic [ELEM_WIDTH-1:0] mem[DEPTH];

  ptr_t wr_bin, wr_gray;  // write pointer (input clock): binary and Gray
  ptr_t rd_bin, rd_gray;  // read pointer (output clock): binary and Gray
  ptr_t wr_bin_next, rd_bin_next;

  // Synchronizers: only the Gray pointers cross
  (* ASYNC_REG = "TRUE" *) ptr_t wr_gray_meta, wr_gray_sync;  // wr_gray into the output clock
  (* ASYNC_REG = "TRUE" *) ptr_t rd_gray_meta, rd_gray_sync;  // rd_gray into the input clock

  ptr_t wr_seen;  // write pointer as seen by the output side (binary)
  ptr_t rd_seen;  // read pointer as seen by the input side (binary)

  logic full, empty;
  logic hsi;  // input handshake
  logic hso;  // output handshake

  //////////////////////////////////////////////////////////////////////////////////////////////////
  //-ASSIGNMENTS
  //////////////////////////////////////////////////////////////////////////////////////////////////

  assign wr_bin_next = wr_bin + 1'b1;
  assign rd_bin_next = rd_bin + 1'b1;

  assign wr_seen = gray2bin(wr_gray_sync);
  assign rd_seen = gray2bin(rd_gray_sync);

  // Empty: same address, same lap
  assign empty = (wr_seen == rd_bin);

  // Full: same address, the writer is one lap ahead
  assign full = (wr_bin[FIFO_SIZE] != rd_seen[FIFO_SIZE]) &&
                (wr_bin[FIFO_SIZE-1:0] == rd_seen[FIFO_SIZE-1:0]);

  assign elem_in_ready_o  = arst_ni & ~full;
  assign elem_out_valid_o = ~empty;

  assign hsi = elem_in_valid_i & elem_in_ready_o;
  assign hso = elem_out_valid_o & elem_out_ready_i;

  assign elem_in_count_o  = wr_bin - rd_seen;
  assign elem_out_count_o = wr_seen - rd_bin;

  //////////////////////////////////////////////////////////////////////////////////////////////////
  //-INPUT CLOCK DOMAIN
  //////////////////////////////////////////////////////////////////////////////////////////////////

  always_ff @(posedge elem_in_clk_i) begin
    if (hsi) mem[wr_bin[FIFO_SIZE-1:0]] <= elem_in_i;
  end

  always_ff @(posedge elem_in_clk_i or negedge arst_ni) begin
    if (!arst_ni) begin
      wr_bin  <= '0;
      wr_gray <= '0;
    end else if (hsi) begin
      wr_bin  <= wr_bin_next;
      wr_gray <= bin2gray(wr_bin_next);
    end
  end

  // rd_gray into the input clock domain
  if (FIRST_FF_POSEDGE) begin : g_rd_meta_pos
    always_ff @(posedge elem_in_clk_i or negedge arst_ni) begin
      if (!arst_ni) rd_gray_meta <= '0;
      else rd_gray_meta <= rd_gray;
    end
  end else begin : g_rd_meta_neg
    always_ff @(negedge elem_in_clk_i or negedge arst_ni) begin
      if (!arst_ni) rd_gray_meta <= '0;
      else rd_gray_meta <= rd_gray;
    end
  end

  always_ff @(posedge elem_in_clk_i or negedge arst_ni) begin
    if (!arst_ni) rd_gray_sync <= '0;
    else rd_gray_sync <= rd_gray_meta;
  end

  //////////////////////////////////////////////////////////////////////////////////////////////////
  //-OUTPUT CLOCK DOMAIN
  //////////////////////////////////////////////////////////////////////////////////////////////////

  assign elem_out_o = mem[rd_bin[FIFO_SIZE-1:0]];

  always_ff @(posedge elem_out_clk_i or negedge arst_ni) begin
    if (!arst_ni) begin
      rd_bin  <= '0;
      rd_gray <= '0;
    end else if (hso) begin
      rd_bin  <= rd_bin_next;
      rd_gray <= bin2gray(rd_bin_next);
    end
  end

  // wr_gray into the output clock domain
  if (FIRST_FF_POSEDGE) begin : g_wr_meta_pos
    always_ff @(posedge elem_out_clk_i or negedge arst_ni) begin
      if (!arst_ni) wr_gray_meta <= '0;
      else wr_gray_meta <= wr_gray;
    end
  end else begin : g_wr_meta_neg
    always_ff @(negedge elem_out_clk_i or negedge arst_ni) begin
      if (!arst_ni) wr_gray_meta <= '0;
      else wr_gray_meta <= wr_gray;
    end
  end

  always_ff @(posedge elem_out_clk_i or negedge arst_ni) begin
    if (!arst_ni) wr_gray_sync <= '0;
    else wr_gray_sync <= wr_gray_meta;
  end

endmodule