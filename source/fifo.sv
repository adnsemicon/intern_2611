module fifo #(
    parameter int FIFO_SIZE         = 4,
    parameter int DATA_WIDTH        = 8,
    parameter bit ALLOW_FALLTHROUGH = 0
)(
    input logic arst_ni,
    input logic clk_i,

    // Input (write) interface
    input  logic [DATA_WIDTH-1:0] data_in_i,
    input  logic                  data_in_valid_i,
    output logic                  data_in_ready_o,

    // Output (read) interface
    output logic [DATA_WIDTH-1:0] data_out_o,
    output logic                  data_out_valid_o,
    input  logic                  data_out_ready_i,

    // FIFO occupancy
    output logic [FIFO_SIZE:0] count_o
);

    // ========================================================
    // Local Parameters
    // ========================================================

    localparam int DEPTH = 2**FIFO_SIZE;


    // ========================================================
    // Internal Signals
    // ========================================================

    // FIFO memory
    logic [DATA_WIDTH-1:0] mem [0:DEPTH-1];

    // Extended pointers with wraparound bit
    logic [FIFO_SIZE:0] wr_ptr;
    logic [FIFO_SIZE:0] rd_ptr;

    // Status flags
    logic full;
    logic empty;

    // Handshake signals
    logic push;
    logic pop;

    // Fall-through control
    logic bypass;


    // ========================================================
    // FIFO Occupancy
    // ========================================================

    assign count_o = wr_ptr - rd_ptr;


    // ========================================================
    // Full and Empty Detection
    // ========================================================

    assign empty = (count_o == 0);

    assign full = (count_o == DEPTH);


    // ========================================================
    // Valid-Ready Handshake
    // ========================================================

    assign data_in_ready_o = !full;

    assign data_out_valid_o =
        !empty ||
        (ALLOW_FALLTHROUGH && data_in_valid_i);


    // ========================================================
    // PUSH and POP Generation
    // ========================================================

    assign push = data_in_valid_i &&
                  data_in_ready_o;

    assign pop = data_out_valid_o &&
                 data_out_ready_i;


    // ========================================================
    // Fall-through / Bypass Control
    // ========================================================

    assign bypass = ALLOW_FALLTHROUGH &&
                    empty &&
                    push &&
                    pop;


    // ========================================================
    // Output Data Selection
    // ========================================================

    assign data_out_o =
        (ALLOW_FALLTHROUGH && empty) ?
        data_in_i :
        mem[rd_ptr[FIFO_SIZE-1:0]];


    // ========================================================
    // Memory Write Logic
    // ========================================================

    always_ff @(posedge clk_i) begin

        if (arst_ni && push && !bypass) begin

            mem[wr_ptr[FIFO_SIZE-1:0]] <= data_in_i;

        end

    end


    // ========================================================
    // Write Pointer Logic
    // ========================================================

    always_ff @(posedge clk_i or negedge arst_ni) begin

        if (!arst_ni) begin

            wr_ptr <= '0;

        end
        else if (push && !bypass) begin

            wr_ptr <= wr_ptr + 1'b1;

        end

    end


    // ========================================================
    // Read Pointer Logic
    // ========================================================

    always_ff @(posedge clk_i or negedge arst_ni) begin

        if (!arst_ni) begin

            rd_ptr <= '0;

        end
        else if (pop && !bypass) begin

            rd_ptr <= rd_ptr + 1'b1;

        end

    end

endmodule