`timescale 1ns / 1ps

module sync_fifo_tb_v2;

    localparam int      DATA_WIDTH = 8;
    localparam int      FIFO_SIZE  = 4;
    localparam int      DEPTH      = 1 << FIFO_SIZE;   // 16
    localparam realtime CLK_PERIOD = 10.0ns;

    // ------------------------------------------------------------------
    // Signals, gated clock, DUT
    // ------------------------------------------------------------------
    logic                  clk_i = 1'b0;
    bit                    clk_en = 1'b0;
    logic                  arst_ni;
    logic [DATA_WIDTH-1:0] data_in_i;
    logic                  data_in_valid_i;
    wire                   data_in_ready_o;
    wire  [DATA_WIDTH-1:0] data_out_o;
    wire                   data_out_valid_o;
    logic                  data_out_ready_i;
    wire  [FIFO_SIZE:0]    count_o;

    always begin
        if (clk_en) #(CLK_PERIOD / 2.0) clk_i = ~clk_i;
        else begin
            clk_i = 1'b0;
            @(posedge clk_en);
        end
    end

    initial begin
        $dumpfile("dump_v3.vcd");
        $dumpvars(0, sync_fifo_tb_v2);
    end

    sync_fifo_top #(.DATA_WIDTH(DATA_WIDTH), .FIFO_SIZE(FIFO_SIZE)) u_dut (.*);

    // ------------------------------------------------------------------
    // Checking
    // ------------------------------------------------------------------
    string test_sel    = "all";
    int    error_count = 0;
    int    tc_start    = 0;

    task automatic check(input logic [31:0] actual, input logic [31:0] expected, input string msg);
        if (actual !== expected) begin
            error_count++;
            if (error_count <= 20)
                $error("[FAIL] %s: expected %0h, got %0h at %0t", msg, expected, actual, $time);
        end
    endtask

    task automatic report_tc(input string name);
        $display("[%s] %s", name, (error_count == tc_start) ? "PASS" : "FAIL");
        tc_start = error_count;
    endtask

    task automatic expect_empty(input string msg);
        check(data_in_ready_o,  1, {msg, " ready"});
        check(data_out_valid_o, 0, {msg, " valid"});
        check(count_o,          0, {msg, " count"});
    endtask

    task automatic expect_full(input string msg);
        check(data_in_ready_o,  0,     {msg, " ready"});
        check(data_out_valid_o, 1,     {msg, " valid"});
        check(count_o,          DEPTH, {msg, " count"});
    endtask

    // ------------------------------------------------------------------
    // Stimulus helpers
    // ------------------------------------------------------------------
    task automatic clear_stimulus();
        data_in_valid_i  = 1'b0;
        data_out_ready_i = 1'b0;
        data_in_i        = '0;
    endtask

    task automatic apply_reset();
        arst_ni = 1'b0;
        clear_stimulus();
    endtask

    task automatic start_clock();
        clk_en = 1'b1;
    endtask

    task automatic reset_dut();
        @(negedge clk_i);
        apply_reset();
        repeat (2) @(posedge clk_i);
        @(negedge clk_i);
        arst_ni <= 1'b1;
        @(posedge clk_i);
        #1ps;
    endtask

    task automatic fifo_write(input logic [DATA_WIDTH-1:0] data);
        @(negedge clk_i);
        data_in_i       <= data;
        data_in_valid_i <= 1'b1;
        do @(posedge clk_i); while (!data_in_ready_o);
        @(negedge clk_i);
        data_in_valid_i <= 1'b0;
        data_in_i       <= '0;
    endtask

    task automatic fifo_read(output logic [DATA_WIDTH-1:0] data);
        @(negedge clk_i);
        data_out_ready_i <= 1'b1;
        do @(posedge clk_i); while (!data_out_valid_o);
        data = data_out_o;
        @(negedge clk_i);
        data_out_ready_i <= 1'b0;
    endtask

    task automatic fill(input int n, input logic [DATA_WIDTH-1:0] start);
        for (int i = 0; i < n; i++) fifo_write(start + i[DATA_WIDTH-1:0]);
    endtask

    task automatic drain(input int n, input logic [DATA_WIDTH-1:0] start, input string msg);
        logic [DATA_WIDTH-1:0] r;
        for (int i = 0; i < n; i++) begin
            fifo_read(r);
            check(r, start + i[DATA_WIDTH-1:0], msg);
        end
    endtask

    task automatic write_read(input logic [DATA_WIDTH-1:0] data, input string msg);
        logic [DATA_WIDTH-1:0] r;
        fifo_write(data);
        fifo_read(r);
        check(r, data, msg);
    endtask

    // ------------------------------------------------------------------
    // TC1: Reset
    // ------------------------------------------------------------------
    task automatic run_tc1();
        reset_dut();
        fill(4, 8'hA0);
        #1ps;
        check(count_o, 4, "TC1 pre-reset count");

        #3ns;                       // between clock edges
        arst_ni = 1'b0;
        #1ps;
        check(data_in_ready_o,  0, "TC1 async ready");
        check(data_out_valid_o, 0, "TC1 async valid");
        check(count_o,          0, "TC1 async count");

        for (int c = 0; c < 3; c++) begin   // drive both sides during reset
            @(negedge clk_i);
            data_in_i        <= 8'hDE;
            data_in_valid_i  <= 1'b1;
            data_out_ready_i <= 1'b1;
            @(posedge clk_i);
            #1ps;
            check(data_in_ready_o,  0, "TC1 in-reset ready");
            check(data_out_valid_o, 0, "TC1 in-reset valid");
        end

        @(negedge clk_i);
        clear_stimulus();
        arst_ni <= 1'b1;
        @(posedge clk_i);
        #1ps;
        expect_empty("TC1 post-reset");
        write_read(8'h5C, "TC1 post-reset data");
        report_tc("TC1: Reset");
    endtask

    // ------------------------------------------------------------------
    // TC2: Overflow
    // ------------------------------------------------------------------
    task automatic run_tc2();
        reset_dut();
        fill(DEPTH, 8'h10);
        #1ps;
        expect_full("TC2 full");

        for (int k = 0; k < 5; k++) begin
            @(negedge clk_i);
            data_in_i       <= 8'hF0 + k[DATA_WIDTH-1:0];
            data_in_valid_i <= 1'b1;
            @(posedge clk_i);
            #1ps;
            check(data_in_ready_o, 0,     "TC2 overflow ready");
            check(count_o,         DEPTH, "TC2 overflow count");
            check(data_out_o,      8'h10, "TC2 head intact");
        end

        @(negedge clk_i);
        clear_stimulus();
        drain(DEPTH, 8'h10, "TC2 drain");
        #1ps;
        expect_empty("TC2 empty");
        report_tc("TC2: Overflow");
    endtask

    // ------------------------------------------------------------------
    // TC3: Underflow
    // ------------------------------------------------------------------
    task automatic underflow_cycles(input int n);
        @(negedge clk_i);
        data_out_ready_i <= 1'b1;
        for (int c = 0; c < n; c++) begin
            @(posedge clk_i);
            #1ps;
            check(data_out_valid_o, 0, "TC3 underflow valid");
            check(count_o,          0, "TC3 underflow count");
        end
        @(negedge clk_i);
        data_out_ready_i <= 1'b0;
    endtask

    task automatic run_tc3();
        reset_dut();
        underflow_cycles(5);
        fill(4, 8'h40);
        drain(4, 8'h40, "TC3 pre-drain");
        underflow_cycles(5);
        write_read(8'h7E, "TC3 post-underflow data");
        report_tc("TC3: Underflow");
    endtask

    // ------------------------------------------------------------------
    // TC4: Simultaneous read/write at boundaries
    // ------------------------------------------------------------------
    // (c) prefill = 1 or DEPTH-1: write E9 while popping B0
    task automatic sim_rw_mid(input int prefill);
        logic [DATA_WIDTH-1:0] r;
        reset_dut();
        fill(prefill, 8'hB0);

        @(negedge clk_i);
        data_in_i        <= 8'hE9;
        data_in_valid_i  <= 1'b1;
        data_out_ready_i <= 1'b1;
        @(posedge clk_i);
        check(data_in_ready_o && data_out_valid_o, 1, "TC4c ready & valid");
        check(data_out_o, 8'hB0, "TC4c pop");
        #1ps;
        check(count_o, prefill, "TC4c count invariant");
        check(data_out_o, (prefill == 1) ? 8'hE9 : 8'hB1, "TC4c next head");

        @(negedge clk_i);
        clear_stimulus();
        drain(prefill - 1, 8'hB1, "TC4c drain");
        fifo_read(r);
        check(r, 8'hE9, "TC4c last");
    endtask

    task automatic run_tc4();
        logic [DATA_WIDTH-1:0] r;

        // (a) full: write rejected, pop accepted, write accepted next cycle
        reset_dut();
        fill(DEPTH, 8'h80);
        @(negedge clk_i);
        data_in_i        <= 8'hC3;
        data_in_valid_i  <= 1'b1;
        data_out_ready_i <= 1'b1;
        #1ps;
        check(data_in_ready_o, 0, "TC4a full ready");
        @(posedge clk_i);
        check(data_out_o, 8'h80, "TC4a pop");
        #1ps;
        check(count_o, DEPTH - 1, "TC4a count after pop");
        @(negedge clk_i);
        data_out_ready_i <= 1'b0;
        @(posedge clk_i);
        #1ps;
        check(count_o, DEPTH, "TC4a delayed write");
        @(negedge clk_i);
        clear_stimulus();
        drain(DEPTH - 1, 8'h81, "TC4a drain");
        fifo_read(r);
        check(r, 8'hC3, "TC4a last");

        // (b) empty: no same-cycle bypass, valid rises 1 cycle later
        reset_dut();
        @(negedge clk_i);
        data_in_i        <= 8'h5A;
        data_in_valid_i  <= 1'b1;
        data_out_ready_i <= 1'b1;
        #1ps;
        check(data_out_valid_o, 0, "TC4b no bypass");
        @(posedge clk_i);
        @(negedge clk_i);
        data_in_valid_i <= 1'b0;
        #1ps;
        check(data_out_valid_o, 1,     "TC4b delayed valid");
        check(data_out_o,       8'h5A, "TC4b data");
        @(posedge clk_i);
        @(negedge clk_i);
        clear_stimulus();
        #1ps;
        check(count_o, 0, "TC4b empty");

        // (c) count == 1 and count == 15
        sim_rw_mid(1);
        sim_rw_mid(DEPTH - 1);

        report_tc("TC4: Simultaneous R/W");
    endtask

    // ------------------------------------------------------------------
    // TC5: Pointer wrap-around
    // ------------------------------------------------------------------
    task automatic run_tc5();
        logic [DATA_WIDTH-1:0] base;
        reset_dut();

        // wrap near empty (pointers at 14, then cross 15 -> 0)
        fill(14, 8'h00);
        drain(14, 8'h00, "TC5 near-empty pre");
        fill(4, 8'h20);
        drain(4, 8'h20, "TC5 near-empty wrap");

        // wrap near full (fill 15, pop 2, write 3 -> full across wrap)
        fill(15, 8'h30);
        drain(2, 8'h30, "TC5 near-full pre");
        fill(3, 8'h50);
        #1ps;
        expect_full("TC5 near-full");
        drain(13, 8'h32, "TC5 near-full drain 1");
        drain(3,  8'h50, "TC5 near-full drain 2");

        // multi-wrap stress
        for (int round = 0; round < 32; round++) begin
            base = round[DATA_WIDTH-1:0] * 8'h10;
            fill(DEPTH, base);
            expect_full("TC5 round full");
            drain(DEPTH, base, "TC5 round drain");
            expect_empty("TC5 round empty");

            fill(7, base + 8'h05);
            drain(7, base + 8'h05, "TC5 round partial");
            expect_empty("TC5 round partial empty");
        end

        report_tc("TC5: Wrap-Around");
    endtask

    // ------------------------------------------------------------------
    // Main
    // ------------------------------------------------------------------
    initial begin
        if (!$value$plusargs("TEST=%s", test_sel)) test_sel = "all";

        apply_reset();
        #10;
        start_clock();

        $display("\n=== sync_fifo_top TB v3 | DW=%0d DEPTH=%0d TEST=%s ===", DATA_WIDTH, DEPTH, test_sel);

        if (test_sel == "all" || test_sel == "tc1") run_tc1();
        if (test_sel == "all" || test_sel == "tc2") run_tc2();
        if (test_sel == "all" || test_sel == "tc3") run_tc3();
        if (test_sel == "all" || test_sel == "tc4") run_tc4();
        if (test_sel == "all" || test_sel == "tc5") run_tc5();

        #20ns;
        if (error_count == 0) $display("=== ALL TESTS PASSED ===\n");
        else                  $display("=== FAILED (%0d errors) ===\n", error_count);
        $finish;
    end

endmodule