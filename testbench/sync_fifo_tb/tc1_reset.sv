// TC1: Asynchronous Reset
task automatic run_tc1();
    reset_dut();
    fill(4, 8'hA0);
    #1ps;
    check(data_out_valid_o === 1'b1, "TC1 pre-reset valid");

    // Assert reset asynchronously between clock edges
    #3ns;
    arst_ni = 1'b0;
    #1ps;
    check(data_in_ready_o === 1'b0 && data_out_valid_o === 1'b0, "TC1 async reset");

    // Drive valid/ready during reset: outputs stay deasserted
    repeat (3) begin
        @(negedge clk_i);
        data_in_i        <= 8'hDE;
        data_in_valid_i  <= 1'b1;
        data_out_ready_i <= 1'b1;
        @(posedge clk_i);
        #1ps;
        check(data_in_ready_o === 1'b0 && data_out_valid_o === 1'b0, "TC1 during reset");
    end

    @(negedge clk_i);
    clear_stimulus();
    arst_ni <= 1'b1;
    @(posedge clk_i);
    #1ps;
    expect_empty("TC1 post-reset");
    write_read(8'h5C, "TC1 post-reset data");

    report_tc("TC1: Reset");
endtask
