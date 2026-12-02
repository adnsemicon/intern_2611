`timescale 1ns / 1ps

module sync_fifo_top #(
    parameter int DATA_WIDTH = 8,
    parameter int FIFO_SIZE  = 4,
    localparam int PTR_WIDTH = FIFO_SIZE + 1
) (
    // Clock and Asynchronous Active-Low Reset
    input  logic                  clk_i,
    input  logic                  arst_ni,

    // Write Interface (Producer -> FIFO)
    input  logic [DATA_WIDTH-1:0] data_in_i,
    input  logic                  data_in_valid_i,
    output logic                  data_in_ready_o,

    // Read Interface (FIFO -> Consumer, FWFT)
    output logic [DATA_WIDTH-1:0] data_out_o,
    output logic                  data_out_valid_o,
    input  logic                  data_out_ready_i,

    // Occupancy Counter
    output logic [FIFO_SIZE:0]    count_o
);

    // Handshake detection
    logic in_hs;
    logic out_hs;

    assign in_hs  = data_in_valid_i  & data_in_ready_o;
    assign out_hs = data_out_valid_o & data_out_ready_i;

    // Pointers with MSB wrap bit
    logic [PTR_WIDTH-1:0] wr_ptr_reg;
    logic [PTR_WIDTH-1:0] wr_ptr_next;
    logic [PTR_WIDTH-1:0] rd_ptr_reg;
    logic [PTR_WIDTH-1:0] rd_ptr_next;

    logic [FIFO_SIZE-1:0] wr_addr;
    logic [FIFO_SIZE-1:0] rd_addr;

    logic fifo_full;
    logic fifo_empty;

    // Next pointer logic
    assign wr_ptr_next = wr_ptr_reg + 1'b1;
    assign rd_ptr_next = rd_ptr_reg + 1'b1;

    // Write pointer register
    fifo_reg #(
        .DATA_WIDTH (PTR_WIDTH),
        .RESET_VAL  ('0)
    ) u_reg_wr_ptr (
        .clk_i   (clk_i),
        .arst_ni (arst_ni),
        .en_i    (in_hs),
        .d_i     (wr_ptr_next),
        .q_o     (wr_ptr_reg)
    );

    // Read pointer register
    fifo_reg #(
        .DATA_WIDTH (PTR_WIDTH),
        .RESET_VAL  ('0)
    ) u_reg_rd_ptr (
        .clk_i   (clk_i),
        .arst_ni (arst_ni),
        .en_i    (out_hs),
        .d_i     (rd_ptr_next),
        .q_o     (rd_ptr_reg)
    );

    // Registered-pointer status flags (strictly decoupled I/O paths)
    assign fifo_full  = (wr_ptr_reg[FIFO_SIZE] != rd_ptr_reg[FIFO_SIZE]) &&
                        (wr_ptr_reg[FIFO_SIZE-1:0] == rd_ptr_reg[FIFO_SIZE-1:0]);
    assign fifo_empty = (wr_ptr_reg == rd_ptr_reg);

    // Ready / Valid outputs gated by reset deassertion
    assign data_in_ready_o  = arst_ni & ~fifo_full;
    assign data_out_valid_o = arst_ni & ~fifo_empty;

    // Physical RAM addresses & occupancy
    assign wr_addr = wr_ptr_reg[FIFO_SIZE-1:0];
    assign rd_addr = rd_ptr_reg[FIFO_SIZE-1:0];
    assign count_o = wr_ptr_reg - rd_ptr_reg;

    // Storage array (synchronous write, combinational FWFT read)
    fifo_mem #(
        .DATA_WIDTH (DATA_WIDTH),
        .FIFO_SIZE  (FIFO_SIZE)
    ) u_mem (
        .clk_i     (clk_i),
        .wr_en_i   (in_hs),
        .wr_addr_i (wr_addr),
        .wr_data_i (data_in_i),
        .rd_addr_i (rd_addr),
        .rd_data_o (data_out_o)
    );

endmodule
