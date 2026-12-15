module tb_fifo_step4;

  localparam int DATA_WIDTH = 8;
  localparam int ADDR_WIDTH = 2;
  localparam int DEPTH = 2 ** ADDR_WIDTH;

  logic                  arst_ni = 1;
  logic                  wr_clk_i = 0;
  logic                  wr_en_i = 0;
  logic [DATA_WIDTH-1:0] wr_data_i = '0;
  logic                  full_o;
  logic                  rd_clk_i = 0;
  logic                  rd_en_i = 0;
  logic [DATA_WIDTH-1:0] rd_data_o;
  logic                  empty_o;

  fifo_step4 #(
      .DATA_WIDTH(DATA_WIDTH),
      .ADDR_WIDTH(ADDR_WIDTH)
  ) dut (.*);

  // Half periods in ns, changed during the test
  realtime wr_half = 5.0;
  realtime rd_half = 7.0;
  always #(wr_half) wr_clk_i = ~wr_clk_i;
  always #(rd_half) rd_clk_i = ~rd_clk_i;

  // How often each side tries to transfer (percent)
  int wr_pct = 0;
  int rd_pct = 0;

  logic [DATA_WIDTH-1:0] model[$];  // data written but not yet read
  int writes = 0;
  int reads = 0;
  int errors = 0;

  task automatic fail(input string msg);
    errors++;
    $display("FAIL t=%0t %s", $time, msg);
  endtask

  // Drive inputs on the falling edge of each side's own clock
  always @(negedge wr_clk_i) begin
    wr_en_i   = ($urandom % 100) < wr_pct;
    wr_data_i = $urandom;
  end

  always @(negedge rd_clk_i) rd_en_i = ($urandom % 100) < rd_pct;

  // Scoreboard: record accepted writes
  always @(posedge wr_clk_i) begin
    if (wr_en_i && !full_o) begin
      if (model.size() >= DEPTH) fail("overflow: write accepted with no free slot");
      model.push_back(wr_data_i);
      writes++;
    end
  end

  // Scoreboard: check accepted reads (data and order)
  always @(posedge rd_clk_i) begin
    if (rd_en_i && !empty_o) begin
      if (model.size() == 0) fail("underflow: read accepted with nothing stored");
      else begin
        if (rd_data_o !== model[0])
          fail($sformatf("data: got %0h, expected %0h", rd_data_o, model[0]));
        void'(model.pop_front());
      end
      reads++;
    end
  end

  // A Gray pointer may change by only one bit at a time
  logic [ADDR_WIDTH:0] wr_prev = '0;
  logic [ADDR_WIDTH:0] rd_prev = '0;

  function automatic int bits_changed(input logic [ADDR_WIDTH:0] a, input logic [ADDR_WIDTH:0] b);
    bits_changed = 0;
    for (int i = 0; i <= ADDR_WIDTH; i++) if (a[i] !== b[i]) bits_changed++;
  endfunction

  always @(negedge wr_clk_i) begin
    if (bits_changed(dut.wr_gray, wr_prev) > 1) fail("wr_gray changed by more than 1 bit");
    wr_prev = dut.wr_gray;
  end

  always @(negedge rd_clk_i) begin
    if (bits_changed(dut.rd_gray, rd_prev) > 1) fail("rd_gray changed by more than 1 bit");
    rd_prev = dut.rd_gray;
  end

  task automatic run(input int w, input int r, input int cycles);
    wr_pct = w;
    rd_pct = r;
    repeat (cycles) @(posedge wr_clk_i);
  endtask

  // Stop both sides and let the pointers cross
  task automatic settle();
    wr_pct = 0;
    rd_pct = 0;
    repeat (10) @(posedge wr_clk_i);
    repeat (10) @(posedge rd_clk_i);
  endtask

  task automatic expect_full();
    settle();
    if (full_o !== 1'b1 || empty_o !== 1'b0 || model.size() != DEPTH) fail("expected full");
  endtask

  task automatic expect_empty();
    settle();
    if (full_o !== 1'b0 || empty_o !== 1'b1 || model.size() != 0) fail("expected empty");
  endtask

  task automatic stress(input realtime w_half, input realtime r_half);
    wr_half = w_half;
    rd_half = r_half;
    run(100, 100, 500);  // both sides busy
    run(50, 50, 1000);   // random
    run(90, 20, 500);    // mostly writes
    run(20, 90, 500);    // mostly reads
    run(100, 0, 40);
    expect_full();
    run(0, 100, 100);
    expect_empty();
  endtask

  initial begin
    $dumpfile("tb_fifo_step4.vcd");
    $dumpvars(0, tb_fifo_step4);

    // The only reset, at the start
    #1 arst_ni = 0;
    #40 arst_ni = 1;
    wait (full_o === 1'b0);  // write side is out of reset
    repeat (3) @(posedge rd_clk_i);
    expect_empty();

    $display("Test 1: fill until full, keep writing");
    run(100, 0, 30);
    expect_full();

    $display("Test 2: drain until empty, keep reading");
    run(0, 100, 50);
    expect_empty();

    $display("Test 3: write clock faster than read clock");
    stress(3.0, 11.0);

    $display("Test 4: read clock faster than write clock");
    stress(11.0, 3.0);

    $display("Test 5: nearly equal clocks");
    stress(5.0, 5.1);

    if (errors == 0) $display("PASSED: %0d writes, %0d reads, 0 errors", writes, reads);
    else $display("FAILED: %0d errors", errors);
    $finish;
  end

  // Stop if the FIFO hangs
  initial begin
    #1ms;
    $display("FAILED: timeout");
    $finish;
  end

endmodule