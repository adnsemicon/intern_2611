module apb3_slave_tb;
    localparam int ADDR_WIDTH  = 2;
    localparam int DATA_WIDTH  = 16;
    localparam int FIFO_SIZE   = 2;
    localparam int SYNC_STAGES = 2;

    localparam logic [ADDR_WIDTH-1:0] ADDR_STAT = 2'h1;
    localparam logic [ADDR_WIDTH-1:0] ADDR_DOUT = 2'h2;
    localparam logic [ADDR_WIDTH-1:0] ADDR_DIN  = 2'h3;

    logic pclk = 1'b0, presetn;
    logic clk_133 = 1'b0, rst_133_n;

    always #5.0  pclk    = ~pclk;    // 100 MHz
    always #3.75 clk_133 = ~clk_133; // 133.33 MHz

    apb3_if #(ADDR_WIDTH, DATA_WIDTH) apb_if (
        .pclk    (pclk),
        .presetn (presetn)
    );

    apb3_slave_top #(ADDR_WIDTH, DATA_WIDTH, FIFO_SIZE, SYNC_STAGES) dut (
        .pclk      (pclk),
        .presetn   (presetn),
        .clk_133   (clk_133),
        .rst_133_n (rst_133_n),
        .paddr     (apb_if.paddr),
        .pwrite    (apb_if.pwrite),
        .psel      (apb_if.psel),
        .penable   (apb_if.penable),
        .pwdata    (apb_if.pwdata),
        .prdata    (apb_if.prdata),
        .pready    (apb_if.pready),
        .pslverr   (apb_if.pslverr)
    );

    int pass_cnt = 0, fail_cnt = 0;
    logic [DATA_WIDTH-1:0] test_words [4] = '{16'hA001, 16'hA002, 16'hA003, 16'hA004};

    initial begin
        logic [DATA_WIDTH-1:0] rdata;
        logic err;

        presetn   = 1'b0;
        rst_133_n = 1'b0;
        apb_if.reset_bus();

        repeat (5) @(posedge pclk);
        @(posedge clk_133) rst_133_n = 1'b1;
        @(posedge pclk)    presetn   = 1'b1;
        repeat (2) @(posedge pclk);

        apb_if.read(ADDR_STAT, rdata, err);
        if (!err && rdata == 16'h0000) pass_cnt++;
        else begin $display("[FAIL] STAT reset=0x%04h err=%0b", rdata, err); fail_cnt++; end

        for (int i = 0; i < 4; i++) begin
            apb_if.write(ADDR_DOUT, test_words[i], err);
            if (!err) pass_cnt++;
            else begin $display("[FAIL] DOUT[%0d] err=%0b", i, err); fail_cnt++; end
        end

        repeat (25) @(posedge pclk);

        apb_if.read(ADDR_STAT, rdata, err);
        if (!err && rdata == 16'h0204) pass_cnt++;
        else begin $display("[FAIL] STAT loopback=0x%04h (exp 0x0204) err=%0b", rdata, err); fail_cnt++; end

        for (int i = 0; i < 4; i++) begin
            apb_if.read(ADDR_DIN, rdata, err);
            if (!err && rdata == test_words[i]) pass_cnt++;
            else begin $display("[FAIL] DIN[%0d]=0x%04h (exp 0x%04h) err=%0b", i, rdata, test_words[i], err); fail_cnt++; end
        end

        $display("Summary: %0d PASSED, %0d FAILED | RESULT: %s",
                 pass_cnt, fail_cnt, (fail_cnt == 0) ? "PASS" : "FAIL");
        $finish;
    end
endmodule
