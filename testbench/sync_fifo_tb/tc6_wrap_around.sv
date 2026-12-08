// TC6: Pointer Wrap-Around & Pointer-Based Full/Empty (No Count Block)
task automatic run_tc6();
    reset_dut();

    // Advance pointers to non-zero offset, then test full/empty across wrap boundary
    fill(10, 8'h00);
    drain(10, 8'h00, "TC6 offset drain");
    #1ps;
    expect_empty("TC6 offset");

    fill(DEPTH, 8'h20);
    #1ps;
    expect_full("TC6 wrapped");
    drain(DEPTH, 8'h20, "TC6 wrapped drain");
    #1ps;
    expect_empty("TC6 wrapped");

    // Continuous streaming for 3 * DEPTH cycles to wrap MSB pointer bit
    fill(4, 8'h50);
    for (int i = 0; i < (3 * DEPTH); i++) begin
        @(negedge clk_i);
        data_in_i        <= 8'h54 + i[DATA_WIDTH-1:0];
        data_in_valid_i  <= 1'b1;
        data_out_ready_i <= 1'b1;
        #1ps;
        check(data_in_ready_o === 1'b1 && data_out_valid_o === 1'b1, "TC6 stream handshake");
        check(data_out_o === (8'h50 + i[DATA_WIDTH-1:0]), "TC6 stream data");
        @(posedge clk_i);
    end
    @(negedge clk_i);
    clear_stimulus();
    drain(4, 8'h50 + (3 * DEPTH), "TC6 stream tail");
    #1ps;
    expect_empty("TC6 after stream");

    report_tc("TC6: Pointer Wrap-Around");
endtask
