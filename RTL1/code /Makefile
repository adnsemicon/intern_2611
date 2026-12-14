TOP := tb_mux4x1

FILES := -i ../tb
FILES += ../source/*.sv
FILES += ../tb/*.sv

.DEFAULT_GOAL = help

.PHONY: simulate clean help

simulate:
	@$(MAKE) -s clean
	@mkdir -p build
	@echo "*" > build/.gitignore
	@cd build && xvlog -sv $(FILES)
	@cd build && xelab $(TOP) -s snap_$(TOP) -debug all
	@cd build && xsim snap_$(TOP) -R

clean:
	@rm -rf build

help:
	@echo ""
	@echo "SystemVerilog 4:1 MUX Simulation Project"
	@echo "  make simulate    # Run simulation"
	@echo "  make clean       # Remove build files"
	@echo ""