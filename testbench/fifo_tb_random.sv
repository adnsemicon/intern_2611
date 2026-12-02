`timescale 1ns/1ps

module fifo_tb_random;

    localparam int WIDTH = 32;
    localparam int DEPTH = 8;

    localparam int NUM_TESTS = 500;

    logic clk;
    logic rst_n;

    int pass_count = 0;
    int fail_count = 0;

    // Reference FIFO queue
    logic [WIDTH-1:0] expected_q[$];

    logic [WIDTH-1:0] expected_data;
    logic [WIDTH-1:0] actual_data;

    logic wr;
    logic rd;

    logic expected_write;
    logic expected_read;

    logic [WIDTH-1:0] random_data;

    // --------------------------------------------------
    // Interface
    // --------------------------------------------------

    fifo_if #(
        .WIDTH(WIDTH),
        .DEPTH(DEPTH)
    ) bus_if (clk, rst_n);

    // --------------------------------------------------
    // DUT
    // --------------------------------------------------

    fifo_sync #(
        .WIDTH(WIDTH),
        .DEPTH(DEPTH)
    ) dut (
        .clk      (clk),
        .rst_n    (rst_n),

        .din      (bus_if.din),
        .wr_en    (bus_if.wr_en),
        .wr_ready (bus_if.wr_ready),
        .full     (bus_if.full),

        .dout     (bus_if.dout),
        .rd_en    (bus_if.rd_en),
        .rd_valid (bus_if.rd_valid),
        .empty    (bus_if.empty)
    );

    // --------------------------------------------------
    // Clock
    // --------------------------------------------------

    initial clk = 0;
    always #5 clk = ~clk;

    // --------------------------------------------------
    // Random Test Sequence
    // --------------------------------------------------

    initial begin

        rst_n = 0;

        bus_if.wr_en = 0;
        bus_if.rd_en = 0;
        bus_if.din   = 0;

        expected_q.delete();

        repeat (2) @(negedge clk);
        rst_n = 1;

        $display("\n========== RANDOM FIFO TEST ==========");

        for (int i = 0; i < NUM_TESTS; i++) begin

            // Generate random operations
            wr = $urandom_range(0, 1);
            rd = $urandom_range(0, 1);

            random_data = $urandom;

            // Drive at falling edge
            @(negedge clk);

            bus_if.wr_en = wr;
            bus_if.rd_en = rd;
            bus_if.din   = random_data;

            // Determine expected accepted operations
            // from the reference queue BEFORE the edge.

            expected_read =
                rd && (expected_q.size() > 0);

            expected_write =
                wr && (
                    (expected_q.size() < DEPTH) ||
                    expected_read
                );

            // Wait for transaction edge
            @(posedge clk);

            // Update reference queue according to
            // operations accepted at this edge.

            if (expected_read) begin
                expected_data = expected_q.pop_front();
            end

            if (expected_write) begin
                expected_q.push_back(random_data);
            end

            // Wait for DUT nonblocking assignments
            #1;

            // ------------------------------------------
            // Check read data
            // ------------------------------------------

            if (expected_read) begin

                actual_data = bus_if.dout;

                if (actual_data === expected_data) begin

                    pass_count++;

                    $display(
                        "[PASS] Cycle=%0d Expected=%h Actual=%h",
                        i, expected_data, actual_data
                    );

                end
                else begin

                    fail_count++;

                    $error(
                        "[FAIL] Cycle=%0d Expected=%h Actual=%h",
                        i, expected_data, actual_data
                    );

                end

            end

            // ------------------------------------------
            // Check full and empty
            // ------------------------------------------

            if ((bus_if.empty ===
                 (expected_q.size() == 0)) &&

                (bus_if.full ===
                 (expected_q.size() == DEPTH))) begin

                pass_count++;

            end
            else begin

                fail_count++;

                $error(
                    "[FAIL] FIFO status mismatch at cycle %0d",
                    i
                );

            end

        end

        // Disable operations after random testing
        @(negedge clk);
        bus_if.wr_en = 0;
        bus_if.rd_en = 0;

        $display("\n========== RANDOM TEST SUMMARY ==========");
        $display("Total cycles = %0d", NUM_TESTS);
        $display("PASS = %0d", pass_count);
        $display("FAIL = %0d", fail_count);

        if (fail_count == 0)
            $display("RANDOM FIFO TEST PASSED");
        else
            $fatal(1, "RANDOM FIFO TEST FAILED");

        $finish;

    end

endmodule