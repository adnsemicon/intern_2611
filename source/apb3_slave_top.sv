module apb3_slave_top #(
    parameter int ADDR_WIDTH,
    parameter int DATA_WIDTH,
    parameter int FIFO_SIZE,
    parameter int SYNC_STAGES
) (
    input  logic                  pclk,
    input  logic                  presetn,
    input  logic                  clk_133,
    input  logic                  rst_133_n,
    input  logic [ADDR_WIDTH-1:0] paddr,
    input  logic                  pwrite,
    input  logic                  psel,
    input  logic                  penable,
    input  logic [DATA_WIDTH-1:0] pwdata,
    output logic [DATA_WIDTH-1:0] prdata,
    output logic                  pready,
    output logic                  pslverr
);

    logic flush_100, flush_133;
    logic fifo_arst_100_n, fifo_arst_133_n;

    logic [DATA_WIDTH-1:0] out_data, in_data;
    logic                  out_valid, out_ready, in_valid, in_ready;
    logic [FIFO_SIZE:0]    out_count, in_count;

    logic [DATA_WIDTH-1:0] lb_data;
    logic                  lb_valid, lb_ready;

    cdc_2ff_sync #(.DATA_WIDTH(1), .SYNC_STAGES(SYNC_STAGES)) u_sync_flush (
        .clk_i   (clk_133),
        .arst_ni (rst_133_n),
        .d_i     (flush_100),
        .q_o     (flush_133)
    );

    assign fifo_arst_100_n = presetn   & ~flush_100;
    assign fifo_arst_133_n = rst_133_n & ~flush_133;

    apb3_reg_if #(
        .ADDR_WIDTH (ADDR_WIDTH),
        .DATA_WIDTH (DATA_WIDTH),
        .FIFO_SIZE  (FIFO_SIZE)
    ) u_reg_if (
        .pclk        (pclk),        .presetn     (presetn),
        .paddr       (paddr),       .pwrite      (pwrite),
        .psel        (psel),        .penable     (penable),
        .pwdata      (pwdata),      .prdata      (prdata),
        .pready      (pready),      .pslverr     (pslverr),
        .out_data_o  (out_data),    .out_valid_o (out_valid),
        .out_ready_i (out_ready),   .out_count_i (out_count),
        .in_data_i   (in_data),     .in_valid_i  (in_valid),
        .in_ready_o  (in_ready),    .in_count_i  (in_count),
        .flush_o     (flush_100)
    );

    cdc_fifo_top #(
        .DATA_WIDTH  (DATA_WIDTH),
        .FIFO_SIZE   (FIFO_SIZE),
        .SYNC_STAGES (SYNC_STAGES)
    ) u_fifo_out (
        .data_in_clk_i    (pclk),     .data_in_arst_ni  (fifo_arst_100_n),
        .data_in_i        (out_data), .data_in_valid_i  (out_valid),
        .data_in_ready_o  (out_ready),.data_in_count_o  (out_count),
        .data_out_clk_i   (clk_133),  .data_out_arst_ni (fifo_arst_133_n),
        .data_out_o       (lb_data),  .data_out_valid_o (lb_valid),
        .data_out_ready_i (lb_ready), .data_out_count_o ()
    );

    cdc_fifo_top #(
        .DATA_WIDTH  (DATA_WIDTH),
        .FIFO_SIZE   (FIFO_SIZE),
        .SYNC_STAGES (SYNC_STAGES)
    ) u_fifo_in (
        .data_in_clk_i    (clk_133),  .data_in_arst_ni  (fifo_arst_133_n),
        .data_in_i        (lb_data),  .data_in_valid_i  (lb_valid),
        .data_in_ready_o  (lb_ready), .data_in_count_o  (),
        .data_out_clk_i   (pclk),     .data_out_arst_ni (fifo_arst_100_n),
        .data_out_o       (in_data),  .data_out_valid_o (in_valid),
        .data_out_ready_i (in_ready), .data_out_count_o (in_count)
    );

endmodule 
