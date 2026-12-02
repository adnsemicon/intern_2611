`timescale 1ns / 1ps

module fifo_mem #(
    parameter int DATA_WIDTH = 8,
    parameter int FIFO_SIZE  = 4
) (
    input  logic                  clk_i,
    input  logic                  wr_en_i,
    input  logic [FIFO_SIZE-1:0]  wr_addr_i,
    input  logic [DATA_WIDTH-1:0] wr_data_i,
    input  logic [FIFO_SIZE-1:0]  rd_addr_i,
    output logic [DATA_WIDTH-1:0] rd_data_o
);

    localparam int DEPTH = 1 << FIFO_SIZE;

    // Dual-port storage array
    logic [DATA_WIDTH-1:0] mem [0:DEPTH-1];

    // Synchronous write on accepted write handshake
    always_ff @(posedge clk_i) begin
        if (wr_en_i) begin
            mem[wr_addr_i] <= wr_data_i;
        end
    end

    // Combinational (FWFT) read
    assign rd_data_o = mem[rd_addr_i];

endmodule
