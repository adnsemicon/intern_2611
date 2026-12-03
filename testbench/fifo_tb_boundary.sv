`timescale 1ns/1ps

module fifo_tb_boundary;

    localparam int FIFO_SIZE  = 3;
    localparam int DATA_WIDTH = 32;
    localparam int DEPTH      = 2**FIFO_SIZE;

    logic clk;
    logic rst_n;

    int pass_count = 0;
    int fail_count = 0;

    fifo_if #(
        .FIFO_SIZE(FIFO_SIZE),
        .DATA_WIDTH(DATA_WIDTH)
    ) bus_if (.clk_i(clk), .arst_ni(rst_n));

    fifo #(
        .FIFO_SIZE(FIFO_SIZE),
        .DATA_WIDTH(DATA_WIDTH),
        .ALLOW_FALLTHROUGH(0)
    ) dut (
        .arst_ni          (rst_n),
        .clk_i            (clk),
        .data_in_i        (bus_if.data_in_i),
        .data_in_valid_i  (bus_if.data_in_valid_i),
        .data_in_ready_o  (bus_if.data_in_ready_o),
        .data_out_o       (bus_if.data_out_o),
        .data_out_valid_o (bus_if.data_out_valid_o),
        .data_out_ready_i (bus_if.data_out_ready_i),
        .count_o          (bus_if.count_o)
    );

    initial clk = 0;
    always #5 clk = ~clk;

    task automatic check(input string name, input logic [DATA_WIDTH-1:0] expected,
                         input logic [DATA_WIDTH-1:0] actual);
        if (actual === expected) pass_count++;
        else begin
            fail_count++;
            $error("[FAIL] %s: expected=%h actual=%h (time %0t)", name, expected, actual, $time);
        end
    endtask

    task automatic reset_dut();
        rst_n = 0;
        bus_if.data_in_valid_i  = 0;
        bus_if.data_out_ready_i = 0;
        bus_if.data_in_i        = '0;
        repeat (2) @(negedge clk);
        rst_n = 1;
        #1;
    endtask

    // One clock cycle. Handshakes and read data are sampled BEFORE the rising edge,
    // because data_out_o is combinational and moves to the next word after a pop.
    task automatic apply_cycle(
        input  logic                  wr,
        input  logic                  rd,
        input  logic [DATA_WIDTH-1:0] din,
        output logic                  pushed,
        output logic                  popped,
        output logic [DATA_WIDTH-1:0] dout
    );
        @(negedge clk);
        bus_if.data_in_valid_i  = wr;
        bus_if.data_out_ready_i = rd;
        bus_if.data_in_i        = din;
        #1;
        pushed = wr && bus_if.data_in_ready_o;
        popped = rd && bus_if.data_out_valid_o;
        dout   = bus_if.data_out_o;
        @(posedge clk);
        #1;
        bus_if.data_in_valid_i  = 0;
        bus_if.data_out_ready_i = 0;
        #1;
    endtask

    logic pushed, popped;
    logic [DATA_WIDTH-1:0] rd_data;

    initial begin
        reset_dut();
        $display("========== BOUNDARY TEST ==========");

        // TC1: reset
        check("reset count", 0, bus_if.count_o);

        // TC2: fill with 10 .. 10+DEPTH-1
        for (int i = 0; i < DEPTH; i++)
            apply_cycle(1, 0, i + 10, pushed, popped, rd_data);
        check("full count", DEPTH, bus_if.count_o);
        check("full in_ready", 0, bus_if.data_in_ready_o);

        // TC3: overflow attempt
        apply_cycle(1, 0, 999, pushed, popped, rd_data);
        check("overflow rejected", 0, pushed);
        check("count after overflow", DEPTH, bus_if.count_o);

        // TC4: read and write while full: read only
        apply_cycle(1, 1, 100, pushed, popped, rd_data);
        check("full R/W: write rejected", 0, pushed);
        check("full R/W: read accepted", 1, popped);
        check("full R/W: data", 10, rd_data);
        check("full R/W: count", DEPTH - 1, bus_if.count_o);

        // The writer retries on the next cycle
        apply_cycle(1, 0, 100, pushed, popped, rd_data);
        check("retry accepted", 1, pushed);
        check("count after retry", DEPTH, bus_if.count_o);

        // TC5: drain
        for (int i = 1; i < DEPTH; i++) begin
            apply_cycle(0, 1, '0, pushed, popped, rd_data);
            check("drain data", i + 10, rd_data);
        end
        apply_cycle(0, 1, '0, pushed, popped, rd_data);
        check("last data", 100, rd_data);
        check("drained count", 0, bus_if.count_o);

        // TC6: underflow attempt (data_out_o is don't-care while invalid)
        apply_cycle(0, 1, '0, pushed, popped, rd_data);
        check("underflow rejected", 0, popped);
        check("count after underflow", 0, bus_if.count_o);

        // TC7: read and write while empty: write only
        apply_cycle(1, 1, 200, pushed, popped, rd_data);
        check("empty R/W: write accepted", 1, pushed);
        check("empty R/W: no read", 0, popped);
        check("empty R/W: count", 1, bus_if.count_o);

        // TC8: read and write while partly filled
        apply_cycle(1, 1, 201, pushed, popped, rd_data);
        check("partial R/W: data", 200, rd_data);
        check("partial R/W: count", 1, bus_if.count_o);

        apply_cycle(0, 1, '0, pushed, popped, rd_data);
        check("reuse data", 201, rd_data);
        check("final count", 0, bus_if.count_o);

        $display("PASS = %0d  FAIL = %0d", pass_count, fail_count);
        if (fail_count == 0) $display("BOUNDARY TEST PASSED");
        else $fatal(1, "BOUNDARY TEST FAILED");
        $finish;
    end

endmodule
