module tb_pri_enc4x2;
   logic [3:0] i;
   logic [1:0] y;
   logic       v;


   pri_enc4x2 dut (
     .i (i),
     .y (y),
     .v (v)
   );

   
   initial begin
     $monitor("t=%0t | i=%b | y=%0d v=%b", $time, i, y, v);

     for (int a = 0; a < 16; a++) begin
       i = a[3:0];
       #10;
     end

     $finish;
   end
endmodule