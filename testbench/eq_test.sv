module eq_test;

  initial begin

    logic [2:0] a;
    logic [2:0] b;

    logic [1:0] c;

    c = 'x;

    if (c) $display("SATA");

    c = 'b0x; $display("%0d : c:%b", `__LINE__, c);
    c = ~c; $display("%0d : c:%b", `__LINE__, c);
    c = ~c; $display("%0d : c:%b", `__LINE__, c);

    c = 'b0x; $display("%0d : c:%b", `__LINE__, c);
    c = !c; $display("%0d : c:%b", `__LINE__, c);
    c = !c; $display("%0d : c:%b", `__LINE__, c);

    c = 'b0z; $display("%0d : c:%b", `__LINE__, c);
    c = ~c; $display("%0d : c:%b", `__LINE__, c);
    c = ~c; $display("%0d : c:%b", `__LINE__, c);

    c = 'b0z; $display("%0d : c:%b", `__LINE__, c);
    c = !c; $display("%0d : c:%b", `__LINE__, c);
    c = !c; $display("%0d : c:%b", `__LINE__, c);

    $finish;

  end

endmodule