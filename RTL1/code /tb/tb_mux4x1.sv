module tb_mux4x1;
  logic [3:0] a;
  logic [1:0] sel;
  logic       rst_n;
  logic  y;
    


 //instantiation 
 mux4x1 dut(
    .a (a),
    .sel (sel),
    .rst_n (rst_n),
    .y (y)
 );

 initial begin
  $monitor("rst=%b, a=%b, sel=%b, y=%b", rst_n, a, sel, y);
  //reset active
  rst_n = 0;
  a = 4'b1111;
  sel = 2'b01;
  
  //reset inactive 
  rst_n = 1;
  a = 4'b1010;
  sel = 2'd0; #10
  sel = 2'd1; #10
  sel = 2'd2; #10
  sel = 2'd3; #10
 
  a = 4'b0110;
  sel = 2'd0; #10
  sel = 2'd1; #10
  sel = 2'd2; #10
  sel = 2'd3; #10

 rst_n = 0; sel = 2'd1; #20
 $finish;
 end

endmodule 