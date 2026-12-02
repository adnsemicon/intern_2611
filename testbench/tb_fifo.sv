module tb_fifo;

    localparam int WIDTH = 32;
    localparam int DEPTH = 8;

    logic clk;
    logic rst_n;

    int pass_count = 0;
    int fail_count = 0;

    logic [WIDTH-1:0] read_data;

    // --------------------------------------------------
    // Interface
    // --------------------------------------------------

    fifo_if #(
        .WIDTH(WIDTH),
        .DEPTH(DEPTH)
    ) bus_if (
        .clk(clk),
        .rst_n(rst_n)
    );

    // --------------------------------------------------
    // DUT
    // --------------------------------------------------

    fifo #(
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
    // Clock Generator
    // --------------------------------------------------

    initial clk = 0;
    always #5 clk = ~clk;

    // --------------------------------------------------
    // Write Task
    // --------------------------------------------------

    task automatic write_pkt(
        input logic [WIDTH-1:0] data
    );

        @(negedge clk);

        bus_if.wr_en = 1;
        bus_if.din   = data;

        @(posedge clk);
        #1;

        $display("[WRITE] Data = %h", data);

        @(negedge clk);
        bus_if.wr_en = 0;

    endtask

    // --------------------------------------------------
    // Read Task
    // --------------------------------------------------

    task automatic read_pkt(
        output logic [WIDTH-1:0] data
    );

        @(negedge clk);
        bus_if.rd_en = 1;

        @(posedge clk);
        #1;

        data = bus_if.dout;

        @(negedge clk);
        bus_if.rd_en = 0;

    endtask

    // --------------------------------------------------
    // Data Checker
    // --------------------------------------------------

    task automatic check_data(
        input logic [WIDTH-1:0] expected,
        input logic [WIDTH-1:0] actual
    );

        if (actual === expected) begin

            pass_count++;

            $display(
                "[PASS] Expected = %h | Actual = %h",
                expected, actual
            );

        end
        else begin

            fail_count++;

            $error(
                "[FAIL] Expected = %h | Actual = %h",
                expected, actual
            );

        end

    endtask

    // --------------------------------------------------
    // Test Sequence
    // --------------------------------------------------

    initial begin

        rst_n        = 0;
        bus_if.wr_en = 0;
        bus_if.rd_en = 0;
        bus_if.din   = 0;

        repeat (2) @(negedge clk);
        rst_n = 1;

        $display("\n========== BASIC FIFO TEST ==========\n");

        // Test reset state
        if (bus_if.empty === 1'b1) begin
            pass_count++;
            $display("[PASS] FIFO initially empty");
        end
        else begin
            fail_count++;
            $error("[FAIL] FIFO reset failed");
        end

        // Write five packets
        write_pkt(32'hAAAA_BBBB);
        write_pkt(32'hCCCC_DDDD);
        write_pkt(32'hEEEE_FFFF);
        write_pkt(32'h1111_2222);
        write_pkt(32'h3333_4444);

        // Read and verify each packet
        read_pkt(read_data);
        check_data(32'hAAAA_BBBB, read_data);

        read_pkt(read_data);
        check_data(32'hCCCC_DDDD, read_data);

        read_pkt(read_data);
        check_data(32'hEEEE_FFFF, read_data);

        read_pkt(read_data);
        check_data(32'h1111_2222, read_data);

        read_pkt(read_data);
        check_data(32'h3333_4444, read_data);

        // Check empty
        if (bus_if.empty === 1'b1) begin
            pass_count++;
            $display("[PASS] FIFO empty after all reads");
        end
        else begin
            fail_count++;
            $error("[FAIL] FIFO should be empty");
        end

        // Results
        $display("\n========== TEST SUMMARY ==========");
        $display("PASS = %0d", pass_count);
        $display("FAIL = %0d", fail_count);

        if (fail_count == 0)
            $display("BASIC FIFO TEST PASSED");
        else
            $fatal(1, "BASIC FIFO TEST FAILED");

        $finish;

    end

endmodule