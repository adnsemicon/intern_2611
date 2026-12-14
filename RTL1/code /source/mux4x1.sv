module mux4x1(
    input logic [3:0] a,
    input logic [1:0] sel,
    input logic       rst_n,
    output logic y
);
 always_comb begin
   if(!rst_n)  y = 1'b0;
   else y = a[sel];
 end
endmodule