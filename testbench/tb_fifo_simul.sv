module tb_fifo_simul;
  parameter bit FT = 0;  // ALLOW_FALLTHROUGH setting under test
  logic clk = 0, rst_n = 0, iv = 0, ordy = 0, ir, ov;
  logic [7:0] din = 0, dout;
  logic [4:0] cnt;
  logic [7:0] q[$];
  int errors = 0;

  fifo #(.FIFO_SIZE(4), .DATA_WIDTH(8), .ALLOW_FALLTHROUGH(FT)) dut (
    .arst_ni(rst_n), .clk_i(clk),
    .data_in_i(din), .data_in_valid_i(iv), .data_in_ready_o(ir),
    .data_out_o(dout), .data_out_valid_o(ov), .data_out_ready_i(ordy),
    .count_o(cnt));

  always #5 clk = ~clk;

  // Drive at negedge, check handshakes before the posedge, check count after it
  task automatic cycle(input logic w, input logic r, input logic [7:0] d);
    logic push, pop;
    logic [7:0] exp;
    @(negedge clk);
    iv = w; ordy = r; din = d;
    #1;
    push = iv && ir;
    pop  = ov && ordy;
    if (FT && push) q.push_back(d);   // fall-through: new data can leave in the same cycle
    if (pop) begin
      if (q.size() == 0) begin errors++; $display("ERROR: pop on empty model"); end
      else begin
        exp = q.pop_front();
        if (dout !== exp) begin errors++; $display("ERROR: data %h, expected %h", dout, exp); end
      end
    end
    if (!FT && push) q.push_back(d);
    @(posedge clk); #1;
    if (cnt != q.size()) begin errors++; $display("ERROR: count %0d, expected %0d", cnt, q.size()); end
    $display("w=%b r=%b push=%b pop=%b count=%0d", w, r, push, pop, cnt);
  endtask

  initial begin
    repeat (2) @(negedge clk);
    rst_n = 1;

    $display("--- Simultaneous R/W when EMPTY");
    cycle(1, 1, 8'hA0);              // FT=0: write only, count 1; FT=1: bypass, count 0

    $display("--- Simultaneous R/W when PARTLY FILLED");
    while (q.size() < 8) cycle(1, 0, $urandom);
    for (int i = 0; i < 40; i++) cycle(1, 1, 8'h10 + i);  // count stays 8, pointers wrap

    $display("--- Simultaneous R/W when FULL");
    while (q.size() < 16) cycle(1, 0, $urandom);
    cycle(1, 1, 8'hEE);              // read only, count 16 -> 15
    cycle(1, 1, 8'hEF);              // read and write, count 15

    $display("--- Drain");
    while (q.size() > 0) cycle(0, 1, 0);

    if (errors == 0) $display("TEST PASSED");
    else $display("TEST FAILED: %0d errors", errors);
    $finish;
  end
endmodule