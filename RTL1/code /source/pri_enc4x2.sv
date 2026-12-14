module pri_enc4x2(
   input  logic [3:0] i,
   output logic [1:0] y,
   output logic       v
);
  always_comb begin
    v = 1'b1;                 
    casez (i)
      4'b1???: y = 2'd3;
      4'b01??: y = 2'd2;
      4'b001?: y = 2'd1;
      4'b0001: y = 2'd0;
      default: begin          // i == 0000
        y = 2'd0;
        v = 1'b0;
      end
    endcase
  end
endmodule