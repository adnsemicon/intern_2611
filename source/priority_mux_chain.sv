module priority_mux_chain(

    input logic sel_hi, 
    input logic sel_mid,
    input logic a,
    input logic b,
    input logic c,
    output logic y
);    
    always@(*) begin
    if (sel_hi) y=a;
    else if (sel_mid) y=b;
    else y=c;
    end 
endmodule