`timescale 1ns/1ps

module fifo_tb_random;

    localparam int FIFO_SIZE  = 3;
    localparam int DATA_WIDTH = 32;
    localparam int DEPTH      = 2**FIFO_SIZE;
    parameter  bit FT         = 0;   // fall-through mode under test
    localparam int NUM_TESTS  = 500;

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
        .ALLOW_FALLTHROUGH(FT)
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

    logic [DATA_WIDTH-1:0] expected_q[$];

    initial begin
        logic wr, rd, exp_push, exp_pop, pushed, popped;
        logic [DATA_WIDTH-1:0] din, dout, exp_data;

        reset_dut();
        $display("========== RANDOM FIFO TEST ==========");

        for (int i = 0; i < NUM_TESTS; i++) begin
            // Alternate write-heavy and read-heavy phases to reach full and empty
            wr  = $urandom_range(0, 99) < (((i / 50) % 2 == 0) ? 80 : 30);
            rd  = $urandom_range(0, 99) < (((i / 50) % 2 == 0) ? 30 : 80);
            din = $urandom;

            exp_push = wr && (expected_q.size() < DEPTH);
            exp_pop  = rd && ((expected_q.size() > 0) || (FT && wr));

            apply_cycle(wr, rd, din, pushed, popped, dout);

            check("push handshake", exp_push, pushed);
            check("pop handshake", exp_pop, popped);

            if (exp_push) expected_q.push_back(din);
            if (exp_pop) begin
                exp_data = expected_q.pop_front();
                check("read data", exp_data, dout);
            end

            check("count", expected_q.size(), bus_if.count_o);
        end

        $display("PASS = %0d  FAIL = %0d", pass_count, fail_count);
        if (fail_count == 0) $display("RANDOM FIFO TEST PASSED");
        else $fatal(1, "RANDOM FIFO TEST FAILED");
        $finish;
    end

endmodule
