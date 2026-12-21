// TC4: ALLOW_FALLTHROUGH=0 vs ALLOW_FALLTHROUGH=1 (Empty Bypass)
task automatic run_tc4();
    logic [DATA_WIDTH-1:0] rdata;

    reset_dut();
    check(ft_data_in_ready_o === 1'b1 && ft_data_out_valid_o === 1'b0, "TC4 FT reset");

    // 4a: Empty with valid=1, ready=1 -> u_dut does NOT bypass; u_dut_ft bypasses combinationally
    @(negedge clk_i);
    data_in_i        <= 8'hA5;
    data_in_valid_i  <= 1'b1;
    data_out_ready_i <= 1'b1;
    #1ps;
    check(data_in_ready_o === 1'b1 && data_out_valid_o === 1'b0, "TC4a no-FT no bypass");
    check(ft_data_in_ready_o === 1'b1 && ft_data_out_valid_o === 1'b1 && ft_data_out_o === 8'hA5,
          "TC4a FT bypass");
    @(posedge clk_i);
    @(negedge clk_i);
    clear_stimulus();
    #1ps;
    check(ft_data_out_valid_o === 1'b0 && ft_data_in_ready_o === 1'b1, "TC4a FT empty after bypass");
    read_word(rdata);
    check(rdata === 8'hA5, "TC4a no-FT stored drain");

    // 4b: Empty FT with valid=1, ready=0 -> bypass visible, captured into RAM on posedge
    @(negedge clk_i);
    data_in_i       <= 8'h3C;
    data_in_valid_i <= 1'b1;
    #1ps;
    check(ft_data_out_valid_o === 1'b1 && ft_data_out_o === 8'h3C, "TC4b FT capture bypass");
    @(posedge clk_i);
    @(negedge clk_i);
    clear_stimulus();
    #1ps;
    check(ft_data_out_valid_o === 1'b1 && ft_data_out_o === 8'h3C, "TC4b FT stored");
    read_word(rdata);
    check(rdata === 8'h3C, "TC4b drain");
    #1ps;
    check(ft_data_out_valid_o === 1'b0, "TC4b FT empty");

    // 4c: Non-empty FT outputs queued head first (no bypass ahead of queued data)
    write_word(8'h11);
    @(negedge clk_i);
    data_in_i        <= 8'h22;
    data_in_valid_i  <= 1'b1;
    data_out_ready_i <= 1'b1;
    #1ps;
    check(ft_data_out_valid_o === 1'b1 && ft_data_out_o === 8'h11, "TC4c queued head");
    @(posedge clk_i);
    #1ps;
    check(ft_data_out_o === 8'h22, "TC4c next head");
    @(negedge clk_i);
    clear_stimulus();
    read_word(rdata);
    check(rdata === 8'h22, "TC4c drain");
    #1ps;
    check(ft_data_out_valid_o === 1'b0, "TC4c FT empty");

    report_tc("TC4: Fall-Through vs Non-Fall-Through");
endtask
