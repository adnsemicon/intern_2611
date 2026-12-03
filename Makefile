TOP ?= tb_fifo

RTL_FILES := $(wildcard source/*.sv)
IF_FILES  := testbench/fifo_if.sv
TB_FILES  := $(filter-out $(IF_FILES),$(wildcard testbench/*.sv))

.DEFAULT_GOAL := help

.PHONY: help simulate clean basic boundary random

help:
	@echo "Available commands:"
	@echo "make basic     - Run basic FIFO test"
	@echo "make boundary  - Run boundary FIFO test"
	@echo "make random    - Run random FIFO test"
	@echo "make clean     - Remove simulation files"

simulate:
	@mkdir -p build
	cd build && xvlog -sv $(addprefix ../,$(IF_FILES) $(RTL_FILES) $(TB_FILES))
	cd build && xelab $(TOP) -s snap_$(TOP)
	cd build && xsim snap_$(TOP) -runall

basic:
	$(MAKE) simulate TOP=tb_fifo

boundary:
	$(MAKE) simulate TOP=fifo_tb_boundary

random:
	$(MAKE) simulate TOP=fifo_tb_random

clean:
	@rm -rf build