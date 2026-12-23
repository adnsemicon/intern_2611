TOP ?= apb3_slave_tb

INC_DIRS := $(CURDIR)/include $(CURDIR)/testbench
FILES    := $(foreach d,$(INC_DIRS),$(if $(wildcard $(d)),-i $(d)))
FILES    += $(sort $(wildcard $(CURDIR)/interface/*.sv))
FILES    += $(sort $(wildcard $(CURDIR)/source/*.sv))
FILES    += $(sort $(wildcard $(CURDIR)/testbench/*.sv))

.DEFAULT_GOAL := help

.PHONY: simulate
simulate: clean
	@mkdir -p build
	@echo "*" > build/.gitignore
	@cd build && xvlog -sv $(FILES)
	@cd build && xelab $(TOP) -s snap_$(TOP) -debug all
	@cd build && xsim snap_$(TOP) -R

.PHONY: clean
clean:
	@rm -rf build

.PHONY: help
help:
	@echo ""
	@echo "This repository is a SystemVerilog project that compiles and runs with the Xilinx Vivado Simulator command-line tools."
	@echo -e "\033[0;34m  make simulate\033[0m \033[0;35mTOP=\033[0m\033[0;31m<TOP_MODULE_NAME>\033[0m\033[39G\033[0;32m# Simulate the module specified by TOP= (default: $(TOP))\033[0m"
	@echo -e "\033[0;34m  make clean\033[0m\033[39G\033[0;32m# Remove all temporary build files\033[0m"
	@echo "Please read the README.md for further details."
	@echo ""
