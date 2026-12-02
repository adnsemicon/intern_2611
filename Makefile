export SHELL := /bin/bash

TOP    ?= sync_fifo_tb
TEST   ?= all
INJECT ?= 0

BUILD_DIR := $(CURDIR)/build
LOG_DIR   := $(CURDIR)/log

FILELIST += $(shell find $(CURDIR)/interface -mindepth 1 -maxdepth 1 -name "*.sv" 2>/dev/null)
FILELIST += $(shell find $(CURDIR)/source -mindepth 1 -maxdepth 1 -name "*.sv" 2>/dev/null)
FILELIST += $(shell find $(CURDIR)/testbench -mindepth 1 -maxdepth 1 -name "*.sv" 2>/dev/null)

EW_O := | sed "/XSIM 43-4468/d" | grep -a -iE "Error:|Warning:" --color=auto || true
EWHL := | sed "/XSIM 43-4468/d" | grep -a -iE "Error:|Warning:|" --color=auto

$(BUILD_DIR) $(LOG_DIR):
	@echo -e "\033[1;33m>\033[0m Creating $@ directory..."
	@mkdir -p $@
	@echo "*" > $@/.gitignore

ifeq ($(OS),Windows_NT)
XVLOG ?= xvlog.bat
XELAB ?= xelab.bat
XSIM  ?= xsim.bat
else
XVLOG ?= xvlog
XELAB ?= xelab
XSIM  ?= xsim
endif

$(BUILD_DIR)/snap_$(TOP):
	@make -s $(BUILD_DIR)
	@make -s $(LOG_DIR)
	@echo -e "\033[1;33m>\033[0m Compiling $(TOP)..."
	@cd $(BUILD_DIR) && $(XVLOG) -sv $(FILELIST) -log $(LOG_DIR)/xvlog_$(shell date +%Y%m%d_%H%M%S).log $(EW_O)
	@cd $(BUILD_DIR) && $(XELAB) $(TOP) -s snap_$(TOP) -debug all -log $(LOG_DIR)/xelab_$(TOP)_$(shell date +%Y%m%d_%H%M%S).log $(EW_O)
	@echo "" > $(BUILD_DIR)/snap_$(TOP)

.PHONY: run
run:
	@make -s $(BUILD_DIR)/snap_$(TOP)
	@echo -e "\033[1;33m>\033[0m Running $(TOP) (TEST=$(TEST), INJECT=$(INJECT))..."
	@echo "--testplusarg TEST=$(TEST)" > $(BUILD_DIR)/xsim_args
	@echo "--testplusarg INJECT=$(INJECT)" >> $(BUILD_DIR)/xsim_args
	@cd $(BUILD_DIR) && $(XSIM) snap_$(TOP) -f xsim_args -runall -log $(LOG_DIR)/xsim_$(TOP)_$(shell date +%Y%m%d_%H%M%S).log $(EWHL)

.PHONY: all
all:
	@make -s clean
	@make -s run TOP=$(TOP) TEST=$(TEST) INJECT=$(INJECT)

.PHONY: clean
clean:
	@echo -e "\033[1;33m>\033[0m Cleaning $(BUILD_DIR) and $(LOG_DIR) directories."
	@rm -rf $(BUILD_DIR) $(LOG_DIR)
