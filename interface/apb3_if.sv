interface apb3_if #(
    parameter int ADDR_WIDTH = 2,
    parameter int DATA_WIDTH = 16
) (
    input logic pclk,
    input logic presetn
);

    logic [ADDR_WIDTH-1:0] paddr;
    logic                  pwrite;
    logic                  psel;
    logic                  penable;
    logic [DATA_WIDTH-1:0] pwdata;
    logic [DATA_WIDTH-1:0] prdata;
    logic                  pready;
    logic                  pslverr;

    modport master (
        output paddr,
        output pwrite,
        output psel,
        output penable,
        output pwdata,
        input  prdata,
        input  pready,
        input  pslverr
    );

    modport slave (
        input  paddr,
        input  pwrite,
        input  psel,
        input  penable,
        input  pwdata,
        output prdata,
        output pready,
        output pslverr
    );

    task automatic reset_bus();
        paddr   <= '0;
        pwrite  <= 1'b0;
        psel    <= 1'b0;
        penable <= 1'b0;
        pwdata  <= '0;
    endtask

    task automatic transfer(
        input  logic                  write_en,
        input  logic [ADDR_WIDTH-1:0] addr,
        input  logic [DATA_WIDTH-1:0] wdata,
        output logic [DATA_WIDTH-1:0] rdata,
        output logic                  err
    );
        // SETUP phase
        @(posedge pclk);
        paddr   <= addr;
        pwdata  <= write_en ? wdata : '0;
        pwrite  <= write_en;
        psel    <= 1'b1;
        penable <= 1'b0;

        // ACCESS phase
        @(posedge pclk);
        penable <= 1'b1;

        // Wait for transfer completion and sample response before deasserting
        @(posedge pclk iff pready);
        rdata = prdata;
        err   = pslverr;

        psel    <= 1'b0;
        penable <= 1'b0;
        pwrite  <= 1'b0;
        paddr   <= '0;
        pwdata  <= '0;
    endtask

    task automatic write(
        input  logic [ADDR_WIDTH-1:0] addr,
        input  logic [DATA_WIDTH-1:0] data,
        output logic                  err
    );
        logic [DATA_WIDTH-1:0] unused_rdata;
        transfer(1'b1, addr, data, unused_rdata, err);
    endtask

    task automatic read(
        input  logic [ADDR_WIDTH-1:0] addr,
        output logic [DATA_WIDTH-1:0] data,
        output logic                  err
    );
        transfer(1'b0, addr, '0, data, err);
    endtask

endinterface
