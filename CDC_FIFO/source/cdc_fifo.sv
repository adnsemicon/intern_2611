/*
Author : Asadul Akther (rafiasadul27@gmail.com)
This file is part of adnsemicon/adn_common
Copyright (c) 2026 ADN Semiconductors
Licensed under the MIT License
See LICENSE file in the project root for full license information

*/

module adn_common_cdc_fifo #(
    parameter int DATA_WIDTH  = 8,
    parameter int FIFO_SIZE   = 4,
    parameter int SYNC_STAGES = 2
) (
    // Input interface (Write Domain)
    input  logic [DATA_WIDTH-1:0] data_in_i,
    input  logic                  data_in_valid_i,
    output logic                  data_in_ready_o,
    input  logic                  data_in_arst_ni,
    input  logic                  data_in_clk_i,
    output logic [FIFO_SIZE:0]    data_in_count_o,

    // Output interface (Read Domain)
    output logic [DATA_WIDTH-1:0] data_out_o,
    output logic                  data_out_valid_o,
    input  logic                  data_out_ready_i,
    input  logic                  data_out_arst_ni,
    input  logic                  data_out_clk_i,
    output logic [FIFO_SIZE:0]    data_out_count_o
);

    //==================================================
    // LOCAL PARAMETERS
    //==================================================

    localparam int DEPTH = (1 << FIFO_SIZE);

    //==================================================
    // INTERNAL SIGNALS
    //==================================================

    logic common_arst_n;

    logic [DATA_WIDTH-1:0] mem [0:DEPTH-1];

    logic [FIFO_SIZE:0] wr_addr;
    logic [FIFO_SIZE:0] rd_addr;

    logic [FIFO_SIZE:0] wr_addr_next;
    logic [FIFO_SIZE:0] rd_addr_next;

    logic [FIFO_SIZE:0] wpgi;
    logic [FIFO_SIZE:0] rpgi;

    logic [FIFO_SIZE:0] wpgo;
    logic [FIFO_SIZE:0] rpgo;

    logic [FIFO_SIZE:0] wr_ptr_pass;
    logic [FIFO_SIZE:0] rd_ptr_pass;

    logic [FIFO_SIZE:0] wr_addr_;
    logic [FIFO_SIZE:0] rd_addr_;

    logic [FIFO_SIZE:0] wr_ptr_oc [0:SYNC_STAGES-1];
    logic [FIFO_SIZE:0] rd_ptr_ic [0:SYNC_STAGES-1];

    logic in_hs;
    logic out_hs;

    logic full_ic;
    logic empty_oc;

    logic full_next;
    logic empty_next;

    //==================================================
    // RESET
    //==================================================

    assign common_arst_n =
        data_in_arst_ni & data_out_arst_ni;

    //==================================================
    // BINARY TO GRAY CONVERSION
    //==================================================

    function automatic logic [FIFO_SIZE:0] bin_to_gray(
        input logic [FIFO_SIZE:0] bin
    );

        bin_to_gray = bin ^ (bin >> 1);

    endfunction

    //==================================================
    // GRAY TO BINARY CONVERSION
    //==================================================

    function automatic logic [FIFO_SIZE:0] gray_to_bin(
        input logic [FIFO_SIZE:0] gray
    );

        logic [FIFO_SIZE:0] bin;

        bin[FIFO_SIZE] = gray[FIFO_SIZE];

        for (int i = FIFO_SIZE-1; i >= 0; i--) begin
            bin[i] = bin[i+1] ^ gray[i];
        end

        return bin;

    endfunction

    //==================================================
    // POINTER CONVERSION
    //==================================================

    always_comb begin

        wr_addr_ = gray_to_bin(
            wr_ptr_oc[SYNC_STAGES-1]
        );

        rd_addr_ = gray_to_bin(
            rd_ptr_ic[SYNC_STAGES-1]
        );

    end

    //==================================================
    // HANDSHAKE LOGIC
    //==================================================

    always_comb begin

        data_in_ready_o  = ~full_ic;
        data_out_valid_o = ~empty_oc;

        in_hs  = data_in_valid_i & data_in_ready_o;
        out_hs = data_out_valid_o & data_out_ready_i;

    end

    //==================================================
    // NEXT POINTER LOGIC
    //==================================================

    always_comb begin

        wr_addr_next = wr_addr + in_hs;
        rd_addr_next = rd_addr + out_hs;

        wpgi = bin_to_gray(wr_addr_next);
        rpgi = bin_to_gray(rd_addr_next);

    end

    //==================================================
    // FULL DETECTION (INPUT DOMAIN)
    //==================================================

    always_comb begin

        full_next =
            (wpgi ==
             {
                 ~rd_ptr_ic[SYNC_STAGES-1][FIFO_SIZE:FIFO_SIZE-1],
                  rd_ptr_ic[SYNC_STAGES-1][FIFO_SIZE-2:0]
             });

    end

    //==================================================
    // EMPTY DETECTION (OUTPUT DOMAIN)
    //==================================================

    always_comb begin

        empty_next =
            (rpgi == wr_ptr_oc[SYNC_STAGES-1]);

    end

    //==================================================
    // WRITE POINTER REGISTER
    //==================================================

    always_ff @(posedge data_in_clk_i or
                negedge common_arst_n) begin

        if (!common_arst_n) begin

            wr_addr <= '0;
            full_ic <= 1'b0;

        end
        else begin

            wr_addr <= wr_addr_next;
            full_ic <= full_next;

        end

    end

    //==================================================
    // READ POINTER REGISTER
    //==================================================

    always_ff @(posedge data_out_clk_i or
                negedge common_arst_n) begin

        if (!common_arst_n) begin

            rd_addr <= '0;
            empty_oc <= 1'b1;

        end
        else begin

            rd_addr <= rd_addr_next;
            empty_oc <= empty_next;

        end

    end

    //==================================================
    // WRITE POINTER SYNCHRONIZATION
    // INPUT TO OUTPUT DOMAIN
    //==================================================

    always_ff @(posedge data_out_clk_i or
                negedge common_arst_n) begin

        if (!common_arst_n) begin

            for (int i = 0; i < SYNC_STAGES; i++)
                wr_ptr_oc[i] <= '0;

        end
        else begin

            wr_ptr_oc[0] <= wpgi;

            for (int i = 1; i < SYNC_STAGES; i++)
                wr_ptr_oc[i] <= wr_ptr_oc[i-1];

        end

    end

    //==================================================
    // READ POINTER SYNCHRONIZATION
    // OUTPUT TO INPUT DOMAIN
    //==================================================

    always_ff @(posedge data_in_clk_i or
                negedge common_arst_n) begin

        if (!common_arst_n) begin

            for (int i = 0; i < SYNC_STAGES; i++)
                rd_ptr_ic[i] <= '0;

        end
        else begin

            rd_ptr_ic[0] <= rpgi;

            for (int i = 1; i < SYNC_STAGES; i++)
                rd_ptr_ic[i] <= rd_ptr_ic[i-1];

        end

    end

    //==================================================
    // FIFO MEMORY WRITE
    //==================================================

    always_ff @(posedge data_in_clk_i) begin

        if (in_hs) begin

            mem[wr_addr[FIFO_SIZE-1:0]] <= data_in_i;

        end

    end

    //==================================================
    // FIFO MEMORY READ
    //==================================================

    always_comb begin

        data_out_o = mem[rd_addr[FIFO_SIZE-1:0]];

    end

    //==================================================
    // INPUT DOMAIN OCCUPANCY
    //==================================================

    always_comb begin

        data_in_count_o = wr_addr - rd_addr_;

    end

    //==================================================
    // OUTPUT DOMAIN OCCUPANCY
    //==================================================

    always_comb begin

        data_out_count_o = wr_addr_ - rd_addr;

    end

    //==================================================
    // PARAMETER CHECKS
    //==================================================

`ifndef SYNTHESIS
    initial begin

        if (FIFO_SIZE < 2)
            $fatal(1, "FIFO_SIZE must be >= 2");

        if (SYNC_STAGES < 2)
            $fatal(1, "SYNC_STAGES must be >= 2");

    end
`endif

endmodule
