FILES := -i ../tb
FILES += ../source/*.sv
FILES += ../tb/*.sv

.DEFAULT_GOAL = help

.PHONY: simulate wave clean help check_top

check_top:
ifndef TOP
	$(error TOP is not set. Use: make simulate TOP=<testbench_module_name>)
endif

simulate: check_top
	@$(MAKE) -s clean
	@mkdir -p build
	@echo "*" > build/.gitignore
	@cd build && xvlog -sv $(FILES)
	@cd build && xelab $(TOP) -s snap_$(TOP) -debug all -timescale 1ns/1ps
	@cd build && xsim snap_$(TOP) -R

wave: check_top
	@test -f build/$(TOP).vcd || $(MAKE) -s simulate
	@gtkwave build/$(TOP).vcd

clean:
	@rm -rf build

help:
	@echo ""
	@echo "SystemVerilog FIFO Simulation Project"
	@echo "  make simulate TOP=<tb_name>   # Run simulation"
	@echo "  make wave     TOP=<tb_name>   # Open waveform in GTKWave"
	@echo "  make clean                    # Remove build files"
	@echo ""
	@echo "Example: make simulate TOP=tb_fifo_step4"
	@echo ""