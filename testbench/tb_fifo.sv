module tb_fifo;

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
    logic [DATA_WIDTH-1:0] pkt [5] = '{32'hAAAA_BBBB, 32'hCCCC_DDDD, 32'hEEEE_FFFF,
                                       32'h1111_2222, 32'h3333_4444};

    initial begin
        reset_dut();
        $display("========== BASIC FIFO TEST ==========");
        check("reset count", 0, bus_if.count_o);
        check("reset out_valid", 0, bus_if.data_out_valid_o);
        check("reset in_ready", 1, bus_if.data_in_ready_o);

        foreach (pkt[i]) begin
            apply_cycle(1, 0, pkt[i], pushed, popped, rd_data);
            check("push accepted", 1, pushed);
            check("count after push", i + 1, bus_if.count_o);
        end

        foreach (pkt[i]) begin
            apply_cycle(0, 1, '0, pushed, popped, rd_data);
            check("pop accepted", 1, popped);
            check("read data", pkt[i], rd_data);
            check("count after pop", 4 - i, bus_if.count_o);
        end

        check("empty at end", 0, bus_if.data_out_valid_o);

        $display("PASS = %0d  FAIL = %0d", pass_count, fail_count);
        if (fail_count == 0) $display("BASIC FIFO TEST PASSED");
        else $fatal(1, "BASIC FIFO TEST FAILED");
        $finish;
    end

endmodule
