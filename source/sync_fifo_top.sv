`timescale 1ns / 1ps

module sync_fifo_top #(
    parameter int DATA_WIDTH        = 8,
    parameter int ADDR_W            = 4,
    parameter bit ALLOW_FALLTHROUGH = 1'b0
) (
    // Clock and Asynchronous Active-Low Reset
    input  logic                  clk_i,
    input  logic                  arst_ni,

    // Write Interface (Producer -> FIFO)
    input  logic [DATA_WIDTH-1:0] data_in_i,
    input  logic                  data_in_valid_i,
    output logic                  data_in_ready_o,

    // Read Interface (FIFO -> Consumer, FWFT + Fall-Through)
    output logic [DATA_WIDTH-1:0] data_out_o,
    output logic                  data_out_valid_o,
    input  logic                  data_out_ready_i
);

    localparam int PTR_WIDTH = ADDR_W + 1;

    // Pointers with MSB wrap bit
    logic [PTR_WIDTH-1:0] wr_ptr;
    logic [PTR_WIDTH-1:0] rd_ptr;

    // Status and control signals
    logic                  empty;
    logic                  full;
    logic                  ft_empty;
    logic                  byp;
    logic                  wr_en;
    logic                  rd_en;
    logic [DATA_WIDTH-1:0] mem_rd_data;

    // Pointer status flags
    assign empty    = (wr_ptr == rd_ptr);
    assign full     = (wr_ptr == {~rd_ptr[ADDR_W], rd_ptr[ADDR_W-1:0]});
    assign ft_empty = ALLOW_FALLTHROUGH & empty;

    // Ready / Valid outputs gated by reset deassertion
    assign data_out_valid_o = arst_ni & (~empty | (ft_empty & data_in_valid_i));
    assign data_in_ready_o  = arst_ni & (~full  | data_out_ready_i);
    assign data_out_o       = ft_empty ? data_in_i : mem_rd_data;

    // Read/write enables (bypass skips memory write)
    assign byp   = ft_empty & data_in_valid_i & data_out_ready_i;
    assign rd_en = ~empty & data_out_ready_i;
    assign wr_en = data_in_valid_i & data_in_ready_o & ~byp;

    // Pointer registers
    always_ff @(posedge clk_i or negedge arst_ni) begin
        if (!arst_ni) begin
            wr_ptr <= '0;
            rd_ptr <= '0;
        end else begin
            if (wr_en) wr_ptr <= wr_ptr + 1'b1;
            if (rd_en) rd_ptr <= rd_ptr + 1'b1;
        end
    end

    // Storage array (synchronous write, combinational FWFT read)
    fifo_mem #(
        .DATA_WIDTH (DATA_WIDTH),
        .ADDR_W     (ADDR_W)
    ) u_mem (
        .clk_i     (clk_i),
        .wr_en_i   (wr_en),
        .wr_addr_i (wr_ptr[ADDR_W-1:0]),
        .wr_data_i (data_in_i),
        .rd_addr_i (rd_ptr[ADDR_W-1:0]),
        .rd_data_o (mem_rd_data)
    );

endmodule
