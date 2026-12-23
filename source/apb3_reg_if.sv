module apb3_reg_if #(
    parameter int ADDR_WIDTH,
    parameter int DATA_WIDTH,
    parameter int FIFO_SIZE
) (
    // APB3 Slave Interface (100 MHz Domain)
    input  logic                      pclk,
    input  logic                      presetn,
    input  logic [ADDR_WIDTH-1:0]     paddr,
    input  logic                      pwrite,
    input  logic                      psel,
    input  logic                      penable,
    input  logic [DATA_WIDTH-1:0]     pwdata,
    output logic [DATA_WIDTH-1:0]     prdata,
    output logic                      pready,
    output logic                      pslverr,

    // Output CDC FIFO Write Interface (100 MHz Domain)
    output logic [DATA_WIDTH-1:0]     out_data_o,
    output logic                      out_valid_o,
    input  logic                      out_ready_i,
    input  logic [FIFO_SIZE:0]        out_count_i,

    // Input CDC FIFO Read Interface (100 MHz Domain)
    input  logic [DATA_WIDTH-1:0]     in_data_i,
    input  logic                      in_valid_i,
    output logic                      in_ready_o,
    input  logic [FIFO_SIZE:0]        in_count_i,

    // Flush Control Output (100 MHz Domain)
    output logic                      flush_o
);

    // Register addresses
    localparam logic [ADDR_WIDTH-1:0] ADDR_CTRL = ADDR_WIDTH'(0);
    localparam logic [ADDR_WIDTH-1:0] ADDR_STAT = ADDR_WIDTH'(1);
    localparam logic [ADDR_WIDTH-1:0] ADDR_DOUT = ADDR_WIDTH'(2);
    localparam logic [ADDR_WIDTH-1:0] ADDR_DIN  = ADDR_WIDTH'(3);

    // APB decode
    logic wr, rd;
    assign wr = psel && penable &&  pwrite;
    assign rd = psel && penable && !pwrite;

    // FIFO handshakes
    assign out_data_o  = pwdata;
    assign out_valid_o = wr && (paddr == ADDR_DOUT);
    assign in_ready_o  = rd && (paddr == ADDR_DIN);

    // Stall on full DOUT write or empty DIN read
    assign pready = !((out_valid_o && !out_ready_i) || (in_ready_o && !in_valid_i));

    // Error: write to STAT/DIN, or read from DOUT
    assign pslverr = (wr && (paddr == ADDR_STAT || paddr == ADDR_DIN)) ||
                     (rd && (paddr == ADDR_DOUT));

    // CTRL register: [0] FLUSH (level-sensitive, [DATA_WIDTH-1:1] WARL)
    always_ff @(posedge pclk or negedge presetn) begin
        if (!presetn)
            flush_o <= 1'b0;
        else if (wr && (paddr == ADDR_CTRL))
            flush_o <= pwdata[0];
        else
            flush_o <= flush_o;
    end

    // STAT: {COUNT_IN, COUNT_OUT, TOTAL}
    logic [FIFO_SIZE+1:0] total_count;
    assign total_count = {1'b0, in_count_i} + {1'b0, out_count_i};

    // Read mux
    always_comb begin
        case (paddr)
            ADDR_CTRL: prdata = DATA_WIDTH'(flush_o);
            ADDR_STAT: prdata = DATA_WIDTH'({in_count_i, out_count_i, total_count});
            ADDR_DIN:  prdata = in_data_i;
            default:   prdata = '0;
        endcase
    end

endmodule