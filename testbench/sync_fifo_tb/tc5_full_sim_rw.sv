// TC5: Full FIFO Simultaneous Read + Write
task automatic run_tc5();
    reset_dut();
    fill(DEPTH, 8'h80);
    #1ps;
    expect_full("TC5 prefill");

    // 3 consecutive cycles of simultaneous read + write while full
    for (int k = 0; k < 3; k++) begin
        @(negedge clk_i);
        data_in_i        <= 8'hC0 + k[DATA_WIDTH-1:0];
        data_in_valid_i  <= 1'b1;
        data_out_ready_i <= 1'b1;
        #1ps;
        check(data_in_ready_o === 1'b1 && data_out_valid_o === 1'b1, "TC5 sim R/W handshake");
        check(data_out_o === (8'h80 + k[DATA_WIDTH-1:0]), "TC5 sim R/W pop");
        @(posedge clk_i);
        #1ps;
        check(data_out_o === (8'h81 + k[DATA_WIDTH-1:0]), "TC5 sim R/W next head");
    end

    @(negedge clk_i);
    clear_stimulus();
    #1ps;
    expect_full("TC5 still full");

    drain(DEPTH - 3, 8'h83, "TC5 drain old");
    drain(3,         8'hC0, "TC5 drain new");
    #1ps;
    expect_empty("TC5 empty");

    report_tc("TC5: Full Simultaneous R/W");
endtask
