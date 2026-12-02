module fifo_tb_boundary;

    localparam int WIDTH = 32;
    localparam int DEPTH = 5;

    logic clk;
    logic rst_n;

    int pass_count = 0;
    int fail_count = 0;

    logic [WIDTH-1:0] rd_data;

    fifo_if #(
        .WIDTH(WIDTH),
        .DEPTH(DEPTH)
    ) bus_if (clk, rst_n);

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

    initial clk = 0;
    always #5 clk = ~clk;

    // --------------------------------------------------
    // Apply one clock cycle of FIFO inputs
    // --------------------------------------------------

    task automatic apply_cycle(
        input  logic             wr,
        input  logic             rd,
        input  logic [WIDTH-1:0] data_in,
        output logic [WIDTH-1:0] data_out
    );

        @(negedge clk);

        bus_if.wr_en = wr;
        bus_if.rd_en = rd;
        bus_if.din   = data_in;

        @(posedge clk);
        #1;

        data_out = bus_if.dout;

    endtask

    // --------------------------------------------------
    // Check data
    // --------------------------------------------------

    task automatic check_data(
        input logic [WIDTH-1:0] expected,
        input logic [WIDTH-1:0] actual
    );

        if (actual === expected) begin
            pass_count++;
            $display("[PASS] Expected=%h Actual=%h",
                     expected, actual);
        end
        else begin
            fail_count++;
            $error("[FAIL] Expected=%h Actual=%h",
                   expected, actual);
        end

    endtask

    // --------------------------------------------------
    // Check status
    // --------------------------------------------------

    task automatic check_status(
        input logic expected_full,
        input logic expected_empty
    );

        if ((bus_if.full  === expected_full) &&
            (bus_if.empty === expected_empty)) begin

            pass_count++;
            $display("[PASS] FIFO status correct");

        end
        else begin

            fail_count++;
            $error("[FAIL] Full=%b Empty=%b",
                   bus_if.full, bus_if.empty);

        end

    endtask

    // --------------------------------------------------
    // Test Sequence
    // --------------------------------------------------

    initial begin

        rst_n = 0;

        bus_if.wr_en = 0;
        bus_if.rd_en = 0;
        bus_if.din   = 0;

        repeat (2) @(negedge clk);
        rst_n = 1;

        $display("\n========== BOUNDARY TEST ==========");

        // TC1: Reset condition
        check_status(0, 1);

        // TC2: Fill the FIFO
        for (int i = 0; i < DEPTH; i++) begin
            apply_cycle(1, 0, i + 10, rd_data);
        end

        check_status(1, 0);

        // TC3: Attempt overflow
        // Data 999 should not be stored.
        apply_cycle(1, 0, 999, rd_data);

        check_status(1, 0);

        // TC4: Simultaneous read/write while full
        // Read 10 and write 100.
        apply_cycle(1, 1, 100, rd_data);

        check_data(10, rd_data);
        check_status(1, 0);

        // TC5: Read remaining entries
        // Expected: 11, 12, 13, 14, 100

        for (int i = 1; i < DEPTH; i++) begin

            apply_cycle(0, 1, 0, rd_data);
            check_data(i + 10, rd_data);

        end

        apply_cycle(0, 1, 0, rd_data);
        check_data(100, rd_data);

        check_status(0, 1);

        // TC6: Attempt underflow
        // dout should remain unchanged.
        apply_cycle(0, 1, 0, rd_data);

        check_status(0, 1);
        check_data(100, rd_data);

        // TC7: Verify FIFO reuse after wraparound

        apply_cycle(1, 0, 200, rd_data);
        apply_cycle(1, 0, 201, rd_data);

        apply_cycle(0, 1, 0, rd_data);
        check_data(200, rd_data);

        apply_cycle(0, 1, 0, rd_data);
        check_data(201, rd_data);

        check_status(0, 1);

        $display("\n========== SUMMARY ==========");
        $display("PASS = %0d", pass_count);
        $display("FAIL = %0d", fail_count);

        if (fail_count == 0)
            $display("BOUNDARY TEST PASSED");
        else
            $fatal(1, "BOUNDARY TEST FAILED");

        $finish;

    end

endmodule