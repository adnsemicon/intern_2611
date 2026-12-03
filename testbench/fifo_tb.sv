`timescale 1ns / 1ps

// Simple testbench for the pointer-based synchronous FIFO (ALLOW_FALLTHROUGH = 0)
// Uses fifo_if to connect to the DUT.
module tb_fifo_simple;

  parameter int FIFO_SIZE  = 4;
  parameter int DATA_WIDTH = 8;
  localparam int DEPTH = 1 << FIFO_SIZE;

  logic clk_i = 0;
  logic arst_ni;

  int   errors = 0;

  // Clock: 10 ns period
  always #5 clk_i = ~clk_i;

  // Interface
  fifo_if #(
      .FIFO_SIZE (FIFO_SIZE),
      .DATA_WIDTH(DATA_WIDTH)
  ) fif (
      .clk_i  (clk_i),
      .arst_ni(arst_ni)
  );

  // DUT connected through the interface signals
  fifo #(
      .FIFO_SIZE (FIFO_SIZE),
      .DATA_WIDTH(DATA_WIDTH)
  ) dut (
      .arst_ni         (arst_ni),
      .clk_i           (clk_i),
      .data_in_i       (fif.data_in_i),
      .data_in_valid_i (fif.data_in_valid_i),
      .data_in_ready_o (fif.data_in_ready_o),
      .data_out_o      (fif.data_out_o),
      .data_out_valid_o(fif.data_out_valid_o),
      .data_out_ready_i(fif.data_out_ready_i),
      .count_o         (fif.count_o)
  );

  // Helper: print PASS/FAIL for one check
  task check(input bit ok, input string msg);
    begin
      if (ok) $display("[%0t] PASS: %s", $time, msg);
      else begin
        $display("[%0t] FAIL: %s", $time, msg);
        errors++;
      end
    end
  endtask

  // Push one word (inputs change at negedge, FIFO samples at posedge)
  task push(input [DATA_WIDTH-1:0] d);
    begin
      @(negedge clk_i);
      fif.data_in_i       = d;
      fif.data_in_valid_i = 1;
      @(posedge clk_i);
      #1 fif.data_in_valid_i = 0;
    end
  endtask

  // Pop one word and check it equals the expected value
  task pop(input [DATA_WIDTH-1:0] expected);
    begin
      @(negedge clk_i);
      fif.data_out_ready_i = 1;
      #1;
      check(fif.data_out_valid_o == 1 && fif.data_out_o == expected,
            $sformatf("pop got %0d, expected %0d", fif.data_out_o, expected));
      @(posedge clk_i);
      #1 fif.data_out_ready_i = 0;
    end
  endtask

  initial begin
    // Start values and reset
    arst_ni              = 0;
    fif.data_in_i        = 0;
    fif.data_in_valid_i  = 0;
    fif.data_out_ready_i = 0;
    #22 arst_ni = 1;

    // Test 1: after reset the FIFO is empty
    @(negedge clk_i);
    check(fif.count_o == 0 && fif.data_out_valid_o == 0, "empty after reset");

    // Test 2: push 5 words, then pop them in the same order
    for (int i = 0; i < 5; i++) push(10 + i);
    @(negedge clk_i);
    check(fif.count_o == 5, "count is 5 after 5 pushes");
    for (int i = 0; i < 5; i++) pop(10 + i);
    @(negedge clk_i);
    check(fif.count_o == 0 && fif.data_out_valid_o == 0, "empty after 5 pops");

    // Test 3: fill the FIFO completely
    for (int i = 0; i < DEPTH; i++) push(100 + i);
    @(negedge clk_i);
    check(fif.count_o == DEPTH, "count is DEPTH when full");
    check(fif.data_in_ready_o == 0, "ready is 0 when full");

    // Try one more push while full: it must be ignored
    push(8'hEE);
    @(negedge clk_i);
    check(fif.count_o == DEPTH, "extra push ignored when full");

    // Test 4: empty it again and check the order
    for (int i = 0; i < DEPTH; i++) pop(100 + i);
    @(negedge clk_i);
    check(fif.count_o == 0, "empty after draining");

    // Test 5: push and pop in the same cycle
    push(1);
    push(2);
    push(3);
    @(negedge clk_i);
    fif.data_in_i        = 4;
    fif.data_in_valid_i  = 1;
    fif.data_out_ready_i = 1;
    @(posedge clk_i);
    #1;
    fif.data_in_valid_i  = 0;
    fif.data_out_ready_i = 0;
    check(fif.count_o == 3, "count stays 3 after push+pop in same cycle");
    pop(2);
    pop(3);
    pop(4);

    // Result
    #20;
    if (errors == 0) $display("ALL TESTS PASSED");
    else $display("%0d TEST(S) FAILED", errors);
    $finish;
  end

endmodule