module loop;

  initial $display("=======================================");
  final $display("=======================================");

  initial begin

    // // repeat loop
    // repeat (4) begin
    //   repeat (4) begin
    //     $display("Testing Verilog!");
    //     $display("Testing Verilog!");
    //   end
    // end


    // // for loop
    // // int a[5];
    // // int a[0:4];
    // // int a[4:0];
    // bit [4:0][3:0] a;
    // for (int potato = 0; potato < 5; potato++) begin
    //   a[potato] = potato ** potato;
    // end

    // // foreach loop
    // foreach (a[onion, ginger]) begin
    //   $display("a[%0d][%0d]:%0d", onion, ginger, a[onion][ginger]);
    // end
    // $display("=======================================");
    // foreach (a[onion]) begin
    //   foreach (a[onion][ginger]) begin
    //     $display("a[%0d][%0d]:%0d", onion, ginger, a[onion][ginger]);
    //   end
    // end

    // int attempt;
    // byte unsigned a = 0;
    // while (a < 150) begin
    //     attempt++;
    //     a++;
    //     $display("tried for attempt %0d. a:%0d", attempt, a);
    //     #1ns;
    // end

    // int attempt;
    // byte unsigned a = 0;
    // do begin
    //   attempt++;
    // // //   a++;
    // //   ++a;
    //   $display("tried for attempt A %0d. a:%0d", attempt, a++);

    //   $display("tried for attempt B %0d. a:%0d", attempt, ++a);
    //   #1ns;
    // end while (a < 0);

    int attempt;
    forever begin
      $display("tried for attempt %0d", ++attempt);
      #1ns;
    end


    $finish;
  end

  initial begin
    #1us;
    $fatal(1, "SOMOY SHESH..!");
  end

endmodule