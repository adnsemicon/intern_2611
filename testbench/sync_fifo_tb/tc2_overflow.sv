// TC2: Overflow (Write When Full)
task automatic run_tc2();
    reset_dut();
    fill(DEPTH, 8'h10);
    #1ps;
    expect_full("TC2 full");

    for (int k = 0; k < 5; k++) begin
        @(negedge clk_i);
        data_in_i       <= 8'hF0 + k[DATA_WIDTH-1:0];
        data_in_valid_i <= 1'b1;
        @(posedge clk_i);
        #1ps;
        check(data_in_ready_o === 1'b0,  "TC2 overflow ready");
        check(data_out_o      === 8'h10, "TC2 head intact");
    end

    @(negedge clk_i);
    clear_stimulus();
    drain(DEPTH, 8'h10, "TC2 drain");
    #1ps;
    expect_empty("TC2 empty");

    report_tc("TC2: Overflow");
endtask
