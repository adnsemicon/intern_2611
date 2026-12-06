`timescale 1ns / 1ps

module sync_fifo_tb;

    localparam int      DATA_WIDTH = 8;
    localparam int      ADDR_W     = 4;
    localparam int      DEPTH      = 1 << ADDR_W;
    localparam realtime CLK_PERIOD = 10.0ns;

    // --------------------------------------------------------------------------
    // Signals & Clock
    // --------------------------------------------------------------------------
    logic                  clk_i  = 1'b0;
    bit                    clk_en = 1'b0;
    logic                  arst_ni;
    logic [DATA_WIDTH-1:0] data_in_i;
    logic                  data_in_valid_i;
    wire                   data_in_ready_o;
    wire  [DATA_WIDTH-1:0] data_out_o;
    wire                   data_out_valid_o;
    logic                  data_out_ready_i;

    // Fall-through DUT outputs (shares inputs with u_dut)
    wire                   ft_data_in_ready_o;
    wire  [DATA_WIDTH-1:0] ft_data_out_o;
    wire                   ft_data_out_valid_o;

    always begin
        if (clk_en) #(CLK_PERIOD / 2.0) clk_i = ~clk_i;
        else begin
            clk_i = 1'b0;
            @(posedge clk_en);
        end
    end

    initial begin
        $dumpfile("dump.vcd");
        $dumpvars(0, sync_fifo_tb);
    end

    // --------------------------------------------------------------------------
    // DUT & Interface Instantiation
    // --------------------------------------------------------------------------
    sync_fifo_top #(
        .DATA_WIDTH        (DATA_WIDTH),
        .ADDR_W            (ADDR_W),
        .ALLOW_FALLTHROUGH (1'b0)
    ) u_dut (.*);

    sync_fifo_top #(
        .DATA_WIDTH        (DATA_WIDTH),
        .ADDR_W            (ADDR_W),
        .ALLOW_FALLTHROUGH (1'b1)
    ) u_dut_ft (
        .clk_i            (clk_i),
        .arst_ni          (arst_ni),
        .data_in_i        (data_in_i),
        .data_in_valid_i  (data_in_valid_i),
        .data_in_ready_o  (ft_data_in_ready_o),
        .data_out_o       (ft_data_out_o),
        .data_out_valid_o (ft_data_out_valid_o),
        .data_out_ready_i (data_out_ready_i)
    );

    sync_fifo_if #(.DATA_WIDTH(DATA_WIDTH)) fifo_if (.clk_i(clk_i));
    assign fifo_if.arst_ni          = arst_ni;
    assign fifo_if.data_in_i        = data_in_i;
    assign fifo_if.data_in_valid_i  = data_in_valid_i;
    assign fifo_if.data_in_ready_o  = data_in_ready_o;
    assign fifo_if.data_out_o       = data_out_o;
    assign fifo_if.data_out_valid_o = data_out_valid_o;
    assign fifo_if.data_out_ready_i = data_out_ready_i;

    // --------------------------------------------------------------------------
    // Checking & Stimulus Helpers
    // --------------------------------------------------------------------------
    string test_sel    = "all";
    int    error_count = 0;
    int    tc_errors   = 0;

    task automatic check(input bit cond, input string msg);
        if (!cond) begin
            error_count++;
            if (error_count <= 20) $error("[FAIL] %s at %0t", msg, $time);
        end
    endtask

    task automatic expect_empty(input string msg);
        check(data_in_ready_o === 1'b1 && data_out_valid_o === 1'b0, {msg, " (empty)"});
    endtask

    task automatic expect_full(input string msg);
        check(data_in_ready_o === 1'b0 && data_out_valid_o === 1'b1, {msg, " (full)"});
    endtask

    task automatic report_tc(input string tc_name);
        $display("[%s] %s", tc_name, (error_count == tc_errors) ? "PASS" : "FAIL");
        tc_errors = error_count;
    endtask

    task automatic apply_reset();
        arst_ni          = 1'b0;
        data_in_valid_i  = 1'b0;
        data_out_ready_i = 1'b0;
        data_in_i        = '0;
    endtask

    task automatic start_clock();
        clk_en = 1'b1;
    endtask

    task automatic clear_stimulus();
        data_in_valid_i  <= 1'b0;
        data_out_ready_i <= 1'b0;
        data_in_i        <= '0;
    endtask

    task automatic reset_dut();
        @(negedge clk_i);
        arst_ni <= 1'b0;
        clear_stimulus();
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
        do @(posedge clk_i); while (!data_in_ready_o);
        @(negedge clk_i);
        clear_stimulus();
    endtask

    task automatic read_word(output logic [DATA_WIDTH-1:0] data);
        @(negedge clk_i);
        data_out_ready_i <= 1'b1;
        do @(posedge clk_i); while (!data_out_valid_o);
        data = data_out_o;
        @(negedge clk_i);
        data_out_ready_i <= 1'b0;
    endtask

    task automatic fill(input int n, input logic [DATA_WIDTH-1:0] start);
        for (int i = 0; i < n; i++) write_word(start + i[DATA_WIDTH-1:0]);
    endtask

    task automatic drain(input int n, input logic [DATA_WIDTH-1:0] start, input string msg);
        logic [DATA_WIDTH-1:0] rdata;
        for (int i = 0; i < n; i++) begin
            read_word(rdata);
            check(rdata === (start + i[DATA_WIDTH-1:0]), msg);
        end
    endtask

    task automatic write_read(input logic [DATA_WIDTH-1:0] data, input string msg);
        logic [DATA_WIDTH-1:0] rdata;
        write_word(data);
        read_word(rdata);
        check(rdata === data, msg);
    endtask

    // --------------------------------------------------------------------------
    // Test Cases (included from testbench/sync_fifo_tb/)
    // --------------------------------------------------------------------------
    `include "tc1_reset.sv"
    `include "tc2_overflow.sv"
    `include "tc3_underflow.sv"
    `include "tc4_fallthrough.sv"
    `include "tc5_full_sim_rw.sv"
    `include "tc6_wrap_around.sv"

    // --------------------------------------------------------------------------
    // Main Runner
    // --------------------------------------------------------------------------
    initial begin
        if (!$value$plusargs("TEST=%s", test_sel)) test_sel = "all";

        apply_reset();
        #10;
        start_clock();

        $display("\n=== Synchronous FIFO Verification (DW=%0d DEPTH=%0d TEST=%s) ===",
                 DATA_WIDTH, DEPTH, test_sel);

        if (test_sel == "all" || test_sel == "tc1") run_tc1();
        if (test_sel == "all" || test_sel == "tc2") run_tc2();
        if (test_sel == "all" || test_sel == "tc3") run_tc3();
        if (test_sel == "all" || test_sel == "tc4") run_tc4();
        if (test_sel == "all" || test_sel == "tc5") run_tc5();
        if (test_sel == "all" || test_sel == "tc6") run_tc6();

        #20ns;
        if (error_count == 0) $display("Final Status : ALL TESTS PASSED\n");
        else                  $display("Final Status : VERIFICATION FAILED (%0d errors)\n", error_count);
        $finish;
    end

endmodule
