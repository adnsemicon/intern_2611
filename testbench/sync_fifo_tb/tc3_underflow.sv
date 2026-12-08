// TC3: Underflow (Read When Empty)
task automatic run_tc3();
    reset_dut();

    // Underflow right after reset
    @(negedge clk_i);
    data_out_ready_i <= 1'b1;
    repeat (5) begin
        @(posedge clk_i);
        #1ps;
        expect_empty("TC3 underflow");
    end
    @(negedge clk_i);
    data_out_ready_i <= 1'b0;

    // Fill, drain, and underflow again
    fill(4, 8'h40);
    drain(4, 8'h40, "TC3 pre-drain");
    @(negedge clk_i);
    data_out_ready_i <= 1'b1;
    repeat (5) begin
        @(posedge clk_i);
        #1ps;
        expect_empty("TC3 post-drain underflow");
    end
    @(negedge clk_i);
    data_out_ready_i <= 1'b0;

    write_read(8'h7E, "TC3 post-underflow data");
    report_tc("TC3: Underflow");
endtask
