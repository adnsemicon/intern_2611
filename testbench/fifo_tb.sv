`include "../interface/fifo_if.sv"
`include "../source/fifo_sync.sv"

module fifo_tb;
  logic clk, rst_n;
  fifo_if #(.WIDTH(32), .DEPTH(8)) bus_if (clk, rst_n);

  fifo_sync #(.WIDTH(32), .DEPTH(8)) dut (
    .clk   (clk),
    .rst_n (rst_n),
    .din   (bus_if.din),
    .wr_en (bus_if.wr_en),
    .full  (bus_if.full),
    .dout  (bus_if.dout),
    .rd_en (bus_if.rd_en),
    .empty (bus_if.empty)
  );

  // Clock generator
  initial clk = 0;
  always #5 clk = ~clk;

  // Writer task
  task automatic write_pkt (input logic [31:0] data);
    @(posedge clk);
    bus_if.wr_en <= 1;
    bus_if.din   <= data;
    @(posedge clk);
    bus_if.wr_en <= 0;
  endtask

  // Reader task
  task automatic read_pkt (output logic [31:0] data);
    @(posedge clk);
    bus_if.rd_en <= 1;
    @(posedge clk);
    data = bus_if.dout;
    bus_if.rd_en <= 0;
  endtask

  // Test sequence
  initial begin
    rst_n = 0;
    repeat (2) @(posedge clk);
    rst_n = 1;

    // Write 5 packets
    fork
      begin
        write_pkt(32'hAAAA_BBBB);
        write_pkt(32'hCCCC_DDDD);
        write_pkt(32'hEEEE_FFFF);
        write_pkt(32'h1111_2222);
        write_pkt(32'h3333_4444);
      end
      begin
        logic [31:0] rd_data;
        repeat (3) @(posedge clk);
        repeat (5) read_pkt(rd_data);
        $display("Read: %h", rd_data);
      end
    join

    #20 $finish;
  end
endmodule