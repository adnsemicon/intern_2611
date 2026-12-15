module tb_cdc_fifo #(
    parameter int ELEM_WIDTH       = 8,
    parameter int FIFO_SIZE        = 2,
    parameter bit FIRST_FF_POSEDGE = 1'b0
);

  localparam int DEPTH = 2 ** FIFO_SIZE;

  logic                  arst_ni = 1;
  logic [ELEM_WIDTH-1:0] elem_in_i = '0;
  logic                  elem_in_clk_i = 0;
  logic                  elem_in_valid_i = 0;
  logic                  elem_in_ready_o;
  logic [FIFO_SIZE:0]    elem_in_count_o;
  logic [ELEM_WIDTH-1:0] elem_out_o;
  logic                  elem_out_clk_i = 0;
  logic                  elem_out_valid_o;
  logic                  elem_out_ready_i = 0;
  logic [FIFO_SIZE:0]    elem_out_count_o;

  cdc_fifo #(
      .ELEM_WIDTH(ELEM_WIDTH),
      .FIFO_SIZE(FIFO_SIZE),
      .FIRST_FF_POSEDGE(FIRST_FF_POSEDGE)
  ) dut (.*);

  // Half periods in ns, changed during the test
  realtime in_half = 5.0;
  realtime out_half = 7.0;
  always #(in_half) elem_in_clk_i = ~elem_in_clk_i;
  always #(out_half) elem_out_clk_i = ~elem_out_clk_i;

  // How often each side tries to transfer (percent)
  int in_pct = 0;
  int out_pct = 0;

  logic [ELEM_WIDTH-1:0] model[$];  // accepted but not yet read
  int writes = 0;
  int reads = 0;
  int errors = 0;

  task automatic fail(input string msg);
    errors++;
    if (errors <= 20) $display("FAIL t=%0t %s", $time, msg);
  endtask

  // ---------------------------------------------------------------- source (input side)
  // Valid/ready source: data and valid are held until the transfer is accepted.
  logic in_hs_seen = 0;
  always @(posedge elem_in_clk_i) in_hs_seen <= elem_in_valid_i & elem_in_ready_o;

  always @(negedge elem_in_clk_i) begin
    if (!elem_in_valid_i || in_hs_seen) begin
      elem_in_valid_i = ($urandom % 100) < in_pct;
      elem_in_i       = $urandom;
    end
  end

  // ---------------------------------------------------------------- sink (output side)
  always @(negedge elem_out_clk_i) elem_out_ready_i = ($urandom % 100) < out_pct;

  // ---------------------------------------------------------------- scoreboard
  always @(posedge elem_in_clk_i) begin
    if (elem_in_valid_i && elem_in_ready_o) begin
      if (model.size() >= DEPTH) fail("overflow: write accepted with no free slot");
      model.push_back(elem_in_i);
      writes++;
    end
  end

  logic                  prev_stall = 0;
  logic [ELEM_WIDTH-1:0] prev_data;

  always @(posedge elem_out_clk_i) begin
    if (elem_out_valid_o && model.size() == 0) fail("valid high with nothing stored");
    // While valid and not ready, the output must hold its data and stay valid
    if (prev_stall) begin
      if (!elem_out_valid_o) fail("valid dropped without a read");
      else if (elem_out_o !== prev_data) fail("data changed while stalled");
    end
    prev_stall <= elem_out_valid_o && !elem_out_ready_i;
    prev_data  <= elem_out_o;

    if (elem_out_valid_o && elem_out_ready_i) begin
      if (model.size() > 0) begin
        if (elem_out_o !== model[0])
          fail($sformatf("data: got %0h, expected %0h", elem_out_o, model[0]));
        void'(model.pop_front());
      end
      reads++;
    end
  end

  // Counts: the input count may read high, the output count may read low, never the other way
  always @(negedge elem_in_clk_i) begin
    if (arst_ni) begin
      if (elem_in_count_o < model.size())
        fail($sformatf("elem_in_count_o=%0d is below the real count %0d", elem_in_count_o, model.size()));
      if (elem_in_count_o > DEPTH) fail("elem_in_count_o above DEPTH");
    end
  end

  always @(negedge elem_out_clk_i) begin
    if (arst_ni) begin
      if (elem_out_count_o > model.size())
        fail($sformatf("elem_out_count_o=%0d is above the real count %0d", elem_out_count_o, model.size()));
      if (elem_out_count_o > DEPTH) fail("elem_out_count_o above DEPTH");
    end
  end

  // A Gray pointer may change by only one bit at a time
  logic [FIFO_SIZE:0] wr_prev = '0;
  logic [FIFO_SIZE:0] rd_prev = '0;

  function automatic int bits_changed(input logic [FIFO_SIZE:0] a, input logic [FIFO_SIZE:0] b);
    bits_changed = 0;
    for (int i = 0; i <= FIFO_SIZE; i++) if (a[i] !== b[i]) bits_changed++;
  endfunction

  always @(negedge elem_in_clk_i) begin
    if (bits_changed(dut.wr_gray, wr_prev) > 1) fail("wr_gray changed by more than 1 bit");
    wr_prev = dut.wr_gray;
  end

  always @(negedge elem_out_clk_i) begin
    if (bits_changed(dut.rd_gray, rd_prev) > 1) fail("rd_gray changed by more than 1 bit");
    rd_prev = dut.rd_gray;
  end

  // ---------------------------------------------------------------- helpers
  task automatic run(input int i, input int o, input int cycles);
    in_pct  = i;
    out_pct = o;
    repeat (cycles) @(posedge elem_in_clk_i);
  endtask

  // Stop the traffic and let the pointers cross
  task automatic settle();
    out_pct = 0;
    in_pct  = 0;
    repeat (30) @(posedge elem_in_clk_i);
    repeat (30) @(posedge elem_out_clk_i);
  endtask

  task automatic expect_state(input int n, input string name);
    settle();
    if (model.size() != n) fail($sformatf("%s: model holds %0d, expected %0d", name, model.size(), n));
    if (elem_out_valid_o !== (n > 0)) fail($sformatf("%s: elem_out_valid_o wrong", name));
    if (elem_in_ready_o !== (n < DEPTH)) fail($sformatf("%s: elem_in_ready_o wrong", name));
    if (elem_in_count_o !== n) fail($sformatf("%s: elem_in_count_o=%0d, expected %0d", name, elem_in_count_o, n));
    if (elem_out_count_o !== n) fail($sformatf("%s: elem_out_count_o=%0d, expected %0d", name, elem_out_count_o, n));
  endtask

  task automatic stress(input realtime i_half, input realtime o_half);
    in_half  = i_half;
    out_half = o_half;
    run(100, 100, 500);  // both sides always ready
    run(50, 50, 1000);   // random
    run(90, 20, 500);    // mostly writes (FIFO tends to be full)
    run(20, 90, 500);    // mostly reads (FIFO tends to be empty)
    run(100, 0, 40);
    expect_state(DEPTH, "full");
    run(0, 100, 100);
    expect_state(0, "empty");
  endtask

  // ---------------------------------------------------------------- test
  initial begin
    $dumpfile("tb_cdc_fifo.vcd");
    $dumpvars(0, tb_cdc_fifo);

    // The only reset, at the start
    #1 arst_ni = 0;
    #40 arst_ni = 1;
    repeat (5) @(posedge elem_in_clk_i);

    $display("Test 1: empty after reset");
    expect_state(0, "after reset");

    $display("Test 2: fill until full, keep trying to write");
    run(100, 0, 30);
    expect_state(DEPTH, "full");

    $display("Test 3: drain until empty, keep trying to read");
    run(0, 100, 50);
    expect_state(0, "empty");

    $display("Test 4: input clock faster than output clock");
    stress(3.0, 11.0);

    $display("Test 5: output clock faster than input clock");
    stress(11.0, 3.0);

    $display("Test 6: nearly equal clocks");
    stress(5.0, 5.1);

    if (errors == 0) $display("PASSED: %0d writes, %0d reads, 0 errors", writes, reads);
    else $display("FAILED: %0d errors", errors);
    $finish;
  end

  initial begin
    #3ms;
    $display("FAILED: timeout");
    $finish;
  end

endmodule