module sync_fifo_tb;

    // --------------------------------------------------------------------------
    // DUT Parameters & Clock Settings
    // --------------------------------------------------------------------------
    localparam int      DATA_WIDTH = 8;
    localparam int      FIFO_SIZE  = 4;
    localparam int      DEPTH      = 1 << FIFO_SIZE; // 16 entries
    localparam realtime CLK_PERIOD = 10.0ns;         // 100 MHz

    // --------------------------------------------------------------------------
    // Testbench Signals
    // --------------------------------------------------------------------------
    logic                  clk_i = 1'b0;
    logic                  arst_ni;
    logic [DATA_WIDTH-1:0] data_in_i;
    logic                  data_in_valid_i;
    wire                   data_in_ready_o;
    wire  [DATA_WIDTH-1:0] data_out_o;
    wire                   data_out_valid_o;
    logic                  data_out_ready_i;
    wire  [FIFO_SIZE:0]    count_o;

    always #(CLK_PERIOD / 2.0) clk_i = ~clk_i;

    initial begin
        $dumpfile("dump.vcd");
        $dumpvars(0, sync_fifo_tb);
    end

    // --------------------------------------------------------------------------
    // DUT & Interface Instantiation
    // --------------------------------------------------------------------------
    sync_fifo_top #(
        .DATA_WIDTH (DATA_WIDTH),
        .FIFO_SIZE  (FIFO_SIZE)
    ) u_dut (
        .*
    );

    sync_fifo_if #(
        .DATA_WIDTH (DATA_WIDTH),
        .FIFO_SIZE  (FIFO_SIZE)
    ) fifo_if (
        .clk_i (clk_i)
    );
    assign fifo_if.arst_ni          = arst_ni;
    assign fifo_if.data_in_i        = data_in_i;
    assign fifo_if.data_in_valid_i  = data_in_valid_i;
    assign fifo_if.data_in_ready_o  = data_in_ready_o;
    assign fifo_if.data_out_o       = data_out_o;
    assign fifo_if.data_out_valid_o = data_out_valid_o;
    assign fifo_if.data_out_ready_i = data_out_ready_i;
    assign fifo_if.count_o          = count_o;

    // --------------------------------------------------------------------------
    // Scoreboard & Test Control
    // --------------------------------------------------------------------------
    logic [DATA_WIDTH-1:0] ref_q[$];
    int    inject_id   = 0;
    string test_sel    = "all";
    int    error_count = 0;
    int    tc_errors   = 0;

    // --------------------------------------------------------------------------
    // Reusable Tasks (Checks, Scoreboard & Stimulus)
    // --------------------------------------------------------------------------
    task automatic check_flag(
        input logic  actual,
        input logic  expected,
        input string msg
    );
        if (actual !== expected) begin
            error_count++;
            if (error_count <= 20)
                $error("[FAIL] %s: expected %0b, got %0b at %0t", msg, expected, actual, $time);
        end
    endtask

    task automatic check_data(
        input logic [DATA_WIDTH-1:0] actual,
        input logic [DATA_WIDTH-1:0] expected,
        input string                 msg
    );
        if (actual !== expected) begin
            error_count++;
            if (error_count <= 20)
                $error("[FAIL] %s: expected 0x%02h, got 0x%02h at %0t", msg, expected, actual, $time);
        end
    endtask

    task automatic check_count(
        input int    expected,
        input string msg
    );
        int exp_cnt;
        if (inject_id == 1)
            exp_cnt = expected + 1; // Inject 1: expected count off by +1
        else
            exp_cnt = expected;

        if (int'(count_o) !== exp_cnt) begin
            error_count++;
            if (error_count <= 20)
                $error("[FAIL] %s: expected count %0d, got %0d at %0t", msg, exp_cnt, count_o, $time);
        end
    endtask

    task automatic report_tc(input string tc_name);
        if (error_count == tc_errors)
            $display("[%s] PASS", tc_name);
        else
            $display("[%s] FAIL (%0d errors)", tc_name, error_count - tc_errors);
        tc_errors = error_count;
    endtask

    task automatic reset_dut();
        @(negedge clk_i);
        arst_ni          <= 1'b0;
        data_in_valid_i  <= 1'b0;
        data_in_i        <= '0;
        data_out_ready_i <= 1'b0;
        ref_q.delete();

        repeat (2) @(posedge clk_i);
        @(negedge clk_i);
        arst_ni <= 1'b1;
        @(posedge clk_i);
        #1ps;
    endtask

    task automatic write_word(input logic [DATA_WIDTH-1:0] data);
        @(negedge clk_i);
        data_in_i       <= data;
        data_in_valid_i <= 1'b1;

        @(posedge clk_i);
        while (!data_in_ready_o)
            @(posedge clk_i);

        ref_q.push_back(data);
        @(negedge clk_i);
        data_in_valid_i <= 1'b0;
        data_in_i       <= '0;
    endtask

    task automatic read_word(output logic [DATA_WIDTH-1:0] data);
        @(negedge clk_i);
        data_out_ready_i <= 1'b1;

        @(posedge clk_i);
        while (!data_out_valid_o)
            @(posedge clk_i);

        data = data_out_o;
        @(negedge clk_i);
        data_out_ready_i <= 1'b0;
    endtask

    // --------------------------------------------------------------------------
    // TC1: Asynchronous Reset
    // --------------------------------------------------------------------------
    task automatic run_tc1();
        logic [DATA_WIDTH-1:0] rdata;
        int exp_rst_cnt;

        exp_rst_cnt = (inject_id == 9) ? 1 : 0; // Inject 9: expect non-zero after reset
        reset_dut();

        // Fill 4 entries before asserting reset
        for (int i = 0; i < 4; i++)
            write_word(8'hA0 + i[DATA_WIDTH-1:0]);
        #1ps;
        check_count(4, "TC1 pre-reset fill");

        // Assert reset asynchronously between clock edges and check immediately
        #3ns;
        arst_ni = 1'b0;
        #1ps;
        check_flag(data_in_ready_o,  1'b0, "TC1 async reset ready");
        check_flag(data_out_valid_o, 1'b0, "TC1 async reset valid");
        if (int'(count_o) !== exp_rst_cnt) begin
            error_count++;
            $error("[FAIL] TC1 async reset count: expected %0d, got %0d", exp_rst_cnt, count_o);
        end

        // Drive valid and ready during reset: no handshake may occur
        ref_q.delete();
        for (int c = 0; c < 3; c++) begin
            @(negedge clk_i);
            data_in_i        <= 8'hDE;
            data_in_valid_i  <= 1'b1;
            data_out_ready_i <= 1'b1;
            @(posedge clk_i);
            #1ps;
            check_flag(data_in_ready_o,  1'b0, "TC1 during reset ready");
            check_flag(data_out_valid_o, 1'b0, "TC1 during reset valid");
        end

        // Release reset cleanly and verify idle state
        @(negedge clk_i);
        data_in_valid_i  <= 1'b0;
        data_in_i        <= '0;
        data_out_ready_i <= 1'b0;
        arst_ni          <= 1'b1;
        @(posedge clk_i);
        #1ps;
        check_flag(data_in_ready_o,  1'b1, "TC1 post-reset ready");
        check_flag(data_out_valid_o, 1'b0, "TC1 post-reset valid");
        if (int'(count_o) !== exp_rst_cnt) begin
            error_count++;
            $error("[FAIL] TC1 post-reset count: expected %0d, got %0d", exp_rst_cnt, count_o);
        end

        // Write and read one word to confirm clean operation
        write_word(8'h5C);
        read_word(rdata);
        check_data(rdata, ref_q.pop_front(), "TC1 post-reset read");

        report_tc("TC1: Reset");
    endtask

    // --------------------------------------------------------------------------
    // TC2: Overflow (Write When Full)
    // --------------------------------------------------------------------------
    task automatic run_tc2();
        logic [DATA_WIDTH-1:0] rdata, exp_data;
        logic exp_full_ready;

        exp_full_ready = (inject_id == 3) ? 1'b1 : 1'b0; // Inject 3: expect ready=1 at full
        reset_dut();

        // Fill FIFO to capacity (16 entries)
        for (int i = 0; i < DEPTH; i++)
            write_word(8'h10 + i[DATA_WIDTH-1:0]);
        #1ps;
        check_flag(data_in_ready_o, exp_full_ready, "TC2 full ready");
        check_count(DEPTH, "TC2 full");

        // Keep valid asserted for 5 extra cycles while full
        for (int k = 0; k < 5; k++) begin
            @(negedge clk_i);
            data_in_i       <= 8'hF0 + k[DATA_WIDTH-1:0];
            data_in_valid_i <= 1'b1;
            @(posedge clk_i);
            if (inject_id == 5)
                ref_q.push_back(8'hF0 + k[DATA_WIDTH-1:0]); // Inject 5: expect overflow accepted
            #1ps;
            check_flag(data_in_ready_o, exp_full_ready, "TC2 overflow ready");
            check_count(ref_q.size(), "TC2 overflow");
            check_data(data_out_o, ref_q[0], "TC2 head intact");
        end

        @(negedge clk_i);
        data_in_valid_i <= 1'b0;
        data_in_i       <= '0;

        // Drain all 16 entries and verify exact FIFO ordering
        for (int i = 0; i < DEPTH; i++) begin
            exp_data = ref_q.pop_front();
            if ((inject_id == 2) && (i == 3))
                exp_data = exp_data ^ 8'h01; // Inject 2: flip expected bit
            read_word(rdata);
            check_data(rdata, exp_data, "TC2 drain");
        end
        #1ps;
        check_flag(data_out_valid_o, 1'b0, "TC2 empty valid");
        check_count(0, "TC2 empty");

        report_tc("TC2: Overflow");
    endtask

    // --------------------------------------------------------------------------
    // TC3: Underflow (Read When Empty)
    // --------------------------------------------------------------------------
    task automatic check_underflow_cycles(input int cycles);
        int model_cnt = 0;
        logic exp_valid = (inject_id == 4) ? 1'b1 : 1'b0; // Inject 4: expect valid=1 when empty

        @(negedge clk_i);
        data_out_ready_i <= 1'b1;
        for (int c = 0; c < cycles; c++) begin
            @(posedge clk_i);
            if (inject_id == 6) begin
                model_cnt--; // Inject 6: expect underflow read decrements count
                check_flag(data_out_valid_o && data_out_ready_i, 1'b1, "TC3 underflow pop");
            end
            #1ps;
            check_flag(data_out_valid_o, exp_valid, "TC3 underflow valid");
            check_count(model_cnt, "TC3 underflow");
        end
        @(negedge clk_i);
        data_out_ready_i <= 1'b0;
    endtask

    task automatic run_tc3();
        logic [DATA_WIDTH-1:0] rdata;

        reset_dut();
        check_underflow_cycles(5); // Phase A: underflow right after reset

        // Phase B: fill 4 words, drain cleanly, then repeat underflow
        for (int i = 0; i < 4; i++)
            write_word(8'h40 + i[DATA_WIDTH-1:0]);
        for (int i = 0; i < 4; i++) begin
            read_word(rdata);
            check_data(rdata, ref_q.pop_front(), "TC3 pre-drain");
        end
        check_underflow_cycles(5);

        // Verify no pointer corruption after underflow attempts
        write_word(8'h7E);
        read_word(rdata);
        check_data(rdata, ref_q.pop_front(), "TC3 post-underflow read");

        report_tc("TC3: Underflow");
    endtask

    // --------------------------------------------------------------------------
    // TC4: Simultaneous Read and Write at Boundaries
    // --------------------------------------------------------------------------
    task automatic sim_rw_mid(input int prefill);
        logic [DATA_WIDTH-1:0] rdata;
        reset_dut();
        for (int i = 0; i < prefill; i++)
            write_word(8'hB0 + i[DATA_WIDTH-1:0]);

        @(negedge clk_i);
        data_in_i        <= 8'hE9;
        data_in_valid_i  <= 1'b1;
        data_out_ready_i <= 1'b1;
        @(posedge clk_i);
        check_flag(data_in_ready_o && data_out_valid_o, 1'b1, "TC4c ready & valid");
        check_data(data_out_o, ref_q.pop_front(), "TC4c pop");
        ref_q.push_back(8'hE9);
        #1ps;
        check_count(prefill, "TC4c invariant count");
        check_data(data_out_o, ref_q[0], "TC4c next head");

        @(negedge clk_i);
        data_in_valid_i  <= 1'b0;
        data_out_ready_i <= 1'b0;
        while (ref_q.size() > 0) begin
            read_word(rdata);
            check_data(rdata, ref_q.pop_front(), "TC4c drain");
        end
    endtask

    task automatic run_tc4();
        logic [DATA_WIDTH-1:0] rdata;

        // (a) Full (count == 16): reject write, accept pop, accept write next cycle
        reset_dut();
        for (int i = 0; i < DEPTH; i++)
            write_word(8'h80 + i[DATA_WIDTH-1:0]);

        @(negedge clk_i);
        data_in_i        <= 8'hC3;
        data_in_valid_i  <= 1'b1;
        data_out_ready_i <= 1'b1;
        #1ps;
        check_flag(data_in_ready_o, (inject_id == 7) ? 1'b1 : 1'b0, "TC4a full ready");
        @(posedge clk_i);
        check_data(data_out_o, ref_q.pop_front(), "TC4a full pop");
        if (inject_id == 7)
            ref_q.push_back(8'hC3); // Inject 7: assume write accepted during full pop
        #1ps;
        check_count(ref_q.size(), "TC4a count after pop");

        @(negedge clk_i);
        data_out_ready_i <= 1'b0; // Keep valid=1 next cycle to accept 8'hC3
        @(posedge clk_i);
        ref_q.push_back(8'hC3);
        #1ps;
        check_count(DEPTH, "TC4a delayed write");
        @(negedge clk_i);
        data_in_valid_i <= 1'b0;
        for (int i = 0; i < DEPTH; i++) begin
            read_word(rdata);
            check_data(rdata, ref_q.pop_front(), "TC4a drain");
        end

        // (b) Empty (count == 0): no same-cycle bypass; valid rises 1 cycle later
        reset_dut();
        @(negedge clk_i);
        data_in_i        <= 8'h5A;
        data_in_valid_i  <= 1'b1;
        data_out_ready_i <= 1'b1;
        #1ps;
        check_flag(data_out_valid_o, (inject_id == 8) ? 1'b1 : 1'b0, "TC4b bypass valid");
        @(posedge clk_i);
        ref_q.push_back(8'h5A);
        @(negedge clk_i);
        data_in_valid_i <= 1'b0;
        #1ps;
        check_flag(data_out_valid_o, 1'b1, "TC4b delayed valid");
        check_data(data_out_o, ref_q.pop_front(), "TC4b data");
        @(posedge clk_i);
        @(negedge clk_i);
        data_out_ready_i <= 1'b0;
        #1ps;
        check_count(0, "TC4b empty");

        // (c) Partial boundaries: count == 1 and count == 15
        sim_rw_mid(1);
        sim_rw_mid(DEPTH - 1);

        report_tc("TC4: Simultaneous Boundaries");
    endtask

    // --------------------------------------------------------------------------
    // TC5: Pointer Wrap-Around (Sequential Random Traffic, No fork-join)
    // --------------------------------------------------------------------------
    task automatic run_random_traffic(
        input int total_cycles,
        input int wr_prob_pct,
        input int rd_prob_pct,
        inout int pop_idx
    );
        logic [DATA_WIDTH-1:0] rdata, exp_word;
        bit wr_accepted = 1'b1;

        for (int c = 0; c < total_cycles; c++) begin
            @(negedge clk_i);
            if (!data_in_valid_i || wr_accepted) begin
                if ($urandom_range(0, 99) < wr_prob_pct) begin
                    data_in_i       <= $urandom;
                    data_in_valid_i <= 1'b1;
                end else begin
                    data_in_valid_i <= 1'b0;
                    data_in_i       <= '0;
                end
            end
            data_out_ready_i <= ($urandom_range(0, 99) < rd_prob_pct);

            @(posedge clk_i);
            if (data_out_valid_o && data_out_ready_i) begin
                if ((inject_id == 10) && (pop_idx == 50))
                    exp_word = ref_q[0]; // Inject 10: skip model pop
                else
                    exp_word = ref_q.pop_front();
                if ((inject_id == 2) && (pop_idx == 25))
                    exp_word = exp_word ^ 8'h01;
                check_data(data_out_o, exp_word, "TC5 random pop");
                pop_idx++;
            end

            if (data_in_valid_i && data_in_ready_o) begin
                ref_q.push_back(data_in_i);
                wr_accepted = 1'b1;
            end else begin
                wr_accepted = 1'b0;
            end

            #1ps;
            check_count(ref_q.size(), "TC5 random");
            check_flag(data_in_ready_o,  (ref_q.size() < DEPTH), "TC5 random ready");
            check_flag(data_out_valid_o, (ref_q.size() > 0),     "TC5 random valid");
        end

        @(negedge clk_i);
        data_in_valid_i  <= 1'b0;
        data_out_ready_i <= 1'b0;
        while (ref_q.size() > 0 && data_out_valid_o) begin
            read_word(rdata);
            check_data(rdata, ref_q.pop_front(), "TC5 drain");
        end
    endtask

    task automatic run_tc5();
        logic [DATA_WIDTH-1:0] rdata;
        int pop_idx = 0;

        reset_dut();

        // Directed wrap near empty (advance pointers to 14, drain, wrap across 15 -> 0)
        for (int i = 0; i < 14; i++) write_word($urandom);
        for (int i = 0; i < 14; i++) begin read_word(rdata); check_data(rdata, ref_q.pop_front(), "TC5 near-empty pre"); end
        for (int i = 0; i < 4;  i++) write_word($urandom);
        for (int i = 0; i < 4;  i++) begin read_word(rdata); check_data(rdata, ref_q.pop_front(), "TC5 near-empty wrap"); end

        // Directed wrap near full (fill 15, pop 2, write 3 -> reaches full across wrap)
        for (int i = 0; i < 15; i++) write_word($urandom);
        for (int i = 0; i < 2;  i++) begin read_word(rdata); check_data(rdata, ref_q.pop_front(), "TC5 near-full pre"); end
        for (int i = 0; i < 3;  i++) write_word($urandom);
        #1ps;
        check_flag(data_in_ready_o, 1'b0, "TC5 near-full ready");
        check_count(DEPTH, "TC5 near-full");
        while (ref_q.size() > 0) begin
            read_word(rdata);
            check_data(rdata, ref_q.pop_front(), "TC5 near-full drain");
        end

        // Random traffic across three regimes (thousands of transfers across wrap bit)
        run_random_traffic(1500, 80, 35, pop_idx); // Producer-heavy
        run_random_traffic(1500, 35, 80, pop_idx); // Consumer-heavy
        run_random_traffic(1500, 65, 65, pop_idx); // Balanced

        #1ps;
        check_flag(data_in_ready_o,  1'b1, "TC5 end ready");
        check_flag(data_out_valid_o, 1'b0, "TC5 end valid");
        check_count(0, "TC5 end");

        report_tc("TC5: Pointer Wrap-Around");
    endtask

    // --------------------------------------------------------------------------
    // Main Runner
    // --------------------------------------------------------------------------
    initial begin
        if (!$value$plusargs("INJECT=%d", inject_id)) inject_id = 0;
        if (!$value$plusargs("TEST=%s",   test_sel))  test_sel  = "all";

        arst_ni          = 1'b0;
        data_in_valid_i  = 1'b0;
        data_in_i        = '0;
        data_out_ready_i = 1'b0;

        $display("\n==================================================");
        $display(" Synchronous FIFO Verification (TC1 - TC5)");
        $display(" DW=%0d | DEPTH=%0d | TEST=%s | INJECT=%0d", DATA_WIDTH, DEPTH, test_sel, inject_id);
        $display("==================================================");

        if (test_sel == "all" || test_sel == "tc1") run_tc1();
        if (test_sel == "all" || test_sel == "tc2") run_tc2();
        if (test_sel == "all" || test_sel == "tc3") run_tc3();
        if (test_sel == "all" || test_sel == "tc4") run_tc4();
        if (test_sel == "all" || test_sel == "tc5") run_tc5();

        #20ns;
        $display("==================================================");
        if (error_count == 0)
            $display(" Final Status : ALL TESTS PASSED");
        else
            $display(" Final Status : VERIFICATION FAILED (%0d errors)", error_count);
        $display("==================================================\n");
        $finish;
    end

endmodule
