module fifo #(
    parameter int WIDTH = 32,
    parameter int DEPTH = 8
)(
    input  logic                 clk,
    input  logic                 rst_n,

    // Write interface
    input  logic [WIDTH-1:0]     din,
    input  logic                 wr_en,
    output logic                 wr_ready,
    output logic                 full,

    // Read interface
    output logic [WIDTH-1:0]     dout,
    input  logic                 rd_en,
    output logic                 rd_valid,
    output logic                 empty
);

    localparam int PTR_W = (DEPTH > 1) ? $clog2(DEPTH) : 1;
    localparam int CNT_W = $clog2(DEPTH + 1);

    // FIFO memory
    logic [WIDTH-1:0] mem [0:DEPTH-1];

    // Pointers
    logic [PTR_W-1:0] wr_ptr;
    logic [PTR_W-1:0] rd_ptr;

    // Occupancy counter
    logic [CNT_W-1:0] count;

    // Internal handshake signals
    logic write_fire;
    logic read_fire;

    // --------------------------------------------------
    // Full and Empty Detection
    // --------------------------------------------------

    assign full  = (count == DEPTH);
    assign empty = (count == 0);

    // --------------------------------------------------
    // Valid-Ready Handshake
    // --------------------------------------------------

    assign rd_valid = !empty;

    assign read_fire = rd_en && rd_valid;

    // Can write if not full, or if a read happens
    // simultaneously to free an entry.
    assign wr_ready = !full || read_fire;

    assign write_fire = wr_en && wr_ready;

    // --------------------------------------------------
    // Write Pointer Logic
    // --------------------------------------------------

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            wr_ptr <= '0;
        end
        else if (write_fire) begin

            mem[wr_ptr] <= din;

            if (wr_ptr == DEPTH-1)
                wr_ptr <= '0;
            else
                wr_ptr <= wr_ptr + 1'b1;

        end
    end

    // --------------------------------------------------
    // Read Pointer Logic
    // --------------------------------------------------

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            rd_ptr <= '0;
            dout   <= '0;
        end
        else if (read_fire) begin

            dout <= mem[rd_ptr];

            if (rd_ptr == DEPTH-1)
                rd_ptr <= '0;
            else
                rd_ptr <= rd_ptr + 1'b1;

        end
    end

    // --------------------------------------------------
    // FIFO Occupancy Counter
    // --------------------------------------------------

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            count <= '0;
        end
        else begin

            case ({write_fire, read_fire})

                2'b10: count <= count + 1'b1;

                2'b01: count <= count - 1'b1;

                2'b11: count <= count;

                default: count <= count;

            endcase

        end
    end

endmodule