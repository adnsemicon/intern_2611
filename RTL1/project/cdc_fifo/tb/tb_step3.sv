module tb_fifo_step3;

  localparam int DATA_WIDTH = 8;
  localparam int ADDR_WIDTH = 2;
  localparam int DEPTH = 2 ** ADDR_WIDTH;

  logic                  clk_i = 0;
  logic                  arst_ni = 1;
  logic                  wr_en_i = 0;
  logic [DATA_WIDTH-1:0] wr_data_i = '0;
  logic                  full_o;
  logic                  rd_en_i = 0;
  logic [DATA_WIDTH-1:0] rd_data_o;
  logic                  empty_o;

  fifo_step3 #(
      .DATA_WIDTH(DATA_WIDTH),
      .ADDR_WIDTH(ADDR_WIDTH)
  ) dut (.*);

  always #5 clk_i = ~clk_i;

  // Reference model: what the FIFO should contain
  logic [DATA_WIDTH-1:0] model[$];
  int wr_total = 0;  // accepted writes since reset
  int rd_total = 0;  // accepted reads since reset
  int errors = 0;
  int checks = 0;

  task automatic expect_eq(input string name, input int got, input int exp);
    checks++;
    if (got !== exp) begin
      errors++;
      $display("FAIL t=%0t %s: got %0h, expected %0h", $time, name, got, exp);
    end
  endtask

  function automatic int gray(input int bin);
    return bin ^ (bin >> 1);
  endfunction

  task automatic check_outputs();
    expect_eq("empty_o", empty_o, model.size() == 0);
    expect_eq("full_o", full_o, model.size() == DEPTH);
    expect_eq("wr_bin", dut.wr_bin, wr_total % (2 * DEPTH));
    expect_eq("rd_bin", dut.rd_bin, rd_total % (2 * DEPTH));
    expect_eq("wr_gray", dut.wr_gray, gray(wr_total % (2 * DEPTH)));
    expect_eq("rd_gray", dut.rd_gray, gray(rd_total % (2 * DEPTH)));
    if (model.size() > 0) expect_eq("rd_data_o", rd_data_o, model[0]);
  endtask

  // One clock cycle. Inputs change on the falling edge, away from the active edge.
  task automatic cycle(input logic wr, input logic rd, input logic [DATA_WIDTH-1:0] data);
    logic accept_wr, accept_rd;
    wr_en_i   = wr;
    rd_en_i   = rd;
    wr_data_i = data;

    // Decide using the state BEFORE the clock edge, as the hardware does
    accept_wr = wr && (model.size() < DEPTH);
    accept_rd = rd && (model.size() > 0);

    @(posedge clk_i);
    if (accept_rd) begin
      void'(model.pop_front());
      rd_total++;
    end
    if (accept_wr) begin
      model.push_back(data);
      wr_total++;
    end

    @(negedge clk_i);
    check_outputs();
  endtask

  task automatic reset_dut();
    wr_en_i = 0;
    rd_en_i = 0;
    arst_ni = 0;
    model.delete();
    wr_total = 0;
    rd_total = 0;
    #12;
    check_outputs();
    @(negedge clk_i);
    arst_ni = 1;
  endtask

  initial begin
    $dumpfile("tb_fifo_step3.vcd");
    $dumpvars(0, tb_fifo_step3);

    $display("Test 1: reset");
    #1;
    reset_dut();

    $display("Test 2: fill until full");
    for (int i = 0; i < DEPTH; i++) cycle(1, 0, 8'hA0 + i);

    $display("Test 3: write while full (must be ignored)");
    repeat (3) cycle(1, 0, 8'hEE);

    $display("Test 4: drain until empty");
    repeat (DEPTH) cycle(0, 1, 8'h00);

    $display("Test 5: read while empty (must be ignored)");
    repeat (3) cycle(0, 1, 8'h00);

    $display("Test 6: read and write together while empty");
    cycle(1, 1, 8'h11);

    $display("Test 7: read and write together, partly filled");
    repeat (20) cycle(1, 1, $urandom);

    $display("Test 8: read and write together while full");
    repeat (DEPTH) cycle(1, 0, $urandom);
    cycle(1, 1, 8'h55);

    $display("Test 9: random traffic");
    repeat (1000) cycle($urandom % 2, $urandom % 2, $urandom);
    repeat (500) cycle($urandom % 4 != 0, $urandom % 4 == 0, $urandom);  // mostly writes
    repeat (500) cycle($urandom % 4 == 0, $urandom % 4 != 0, $urandom);  // mostly reads

    if (errors == 0) $display("PASSED: %0d checks, 0 errors", checks);
    else $display("FAILED: %0d errors in %0d checks", errors, checks);
    $finish;
  end

endmodule