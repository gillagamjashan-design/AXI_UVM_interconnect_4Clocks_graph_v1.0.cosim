# ==============================================================================
# Makefile for AXI Interconnect Mesh UVM Testbench with Verilator
# ==============================================================================
# Project: AXI Interconnect Mesh (4-clock design)
# Generated: <current_datetime>2025-11-28T20:27:03.733Z
# Purpose: build & run UVM testbench, generate co-sim files, and provide helper targets
# ==============================================================================

# Directories
TB_DIR := tb
RTL_DIR := rtl
UVM_DIR := verilator_uvm
BUILD_DIR := obj_dir
PARSER_DIR := ParserRudimentery
TB_COSIM_DIR := tb_cosim

# Sources
RTL_SOURCES := $(RTL_DIR)/axi_interconnect.sv \
		$(RTL_DIR)/axi_interconnect_mesh.sv
UVM_SOURCES := $(UVM_DIR)/uvm_pkg.sv
TB_PKG := $(TB_DIR)/axi_tb_pkg.sv
ALL_SV_SOURCES := $(RTL_SOURCES) \
	$(UVM_SOURCES) \
	$(TB_PKG) \
	$(TB_DIR)/axi_interface.sv \
	$(TB_DIR)/tb_top.sv

# Verilator
VERILATOR := verilator
VERILATOR_COMMON_FLAGS := --timing -Wall -Wno-fatal -Wno-TIMESCALEMOD -Wno-WIDTHEXPAND -Wno-WIDTHTRUNC \
	-Wno-CASEINCOMPLETE -Wno-UNSIGNED -Wno-UNOPTFLAT -Wno-BLKANDNBLK --trace --trace-structs --assert
VERILATOR_FLAGS := $(VERILATOR_COMMON_FLAGS) --binary
VERILATOR_XML_FLAGS := $(VERILATOR_COMMON_FLAGS) --xml-only
VERILATOR_INCLUDES := -I$(TB_DIR) -I$(RTL_DIR) -I$(UVM_DIR) -Idashboard_hw -y $(TB_DIR) -y $(TB_DIR)/agents/axi_master \
	-y $(TB_DIR)/agents/axi_slave -y $(TB_DIR)/env -y $(TB_DIR)/sequences -y $(TB_DIR)/tests -y dashboard_hw
VERILATOR_TOP := tb_top
VERILATOR_EXE := $(BUILD_DIR)/V$(VERILATOR_TOP)



# Phony targets
.PHONY: all parser cosim_gen make_cosim_env make_mono_env help clean verilator_xml

# Default
all: help

# Parser
$(PARSER_DIR)/parser:
	@echo "Building parser..."
	$(MAKE) -C $(PARSER_DIR)
	@echo "Parser built: $(PARSER_DIR)/parser"

parser: verilator_xml $(PARSER_DIR)/parser
	@echo "Running parser to generate co-simulation files..."
	./$(PARSER_DIR)/parser
	@echo "Co-simulation files generated in $(TB_COSIM_DIR)/"

# Generate co-sim makefiles
cosim_gen: parser
	@echo "Generating co-simulation Makefiles..."
	python3 scripts/cosimMakefile.py
	@echo "Co-simulation Makefiles generated in $(TB_COSIM_DIR)/"

# Full co-sim env
make_cosim_env: verilator_xml parser cosim_gen
	@echo "Creating Complete Co-Simulation Environment..."
	@echo "Done. Generated files in $(TB_COSIM_DIR)/"

# Create Monolithic Environment
TB_MONO_DIR := tb_mono
make_mono_env:
	@echo "Creating Monolithic Simulation Environment..."
	@python3 scripts/monoMakefile.py
	@echo "Done. Generated Makefile in $(TB_MONO_DIR)/"
	@echo ""
	@echo "To use monolithic environment:"
	@echo "  cd $(TB_MONO_DIR)"
	@echo "  make compile"
	@echo "  make run"

# Verilator XML
verilator_xml: $(ALL_SV_SOURCES)
	@echo "Generating Verilator XML..."
	$(VERILATOR) $(VERILATOR_XML_FLAGS) $(VERILATOR_DEFINES) $(VERILATOR_INCLUDES) --top-module $(VERILATOR_TOP) $(ALL_SV_SOURCES)
	@echo "Verilator XML generated: verilator_output.xml"

# Clean
clean:
	@echo "Cleaning build artifacts..."
	rm -rf $(BUILD_DIR) *.vcd *.log verilator_output.xml $(TB_COSIM_DIR)
	$(MAKE) -C $(DASHBOARD_DIR) clean
	@echo "Clean complete."

# Help
help:
	@echo " ========================================================================"
	@echo " AXI Interconnect Mesh UVM Testbench (4-Clock Multi-Clock Design)"
	@echo " 4x (2 Masters x 2 Slaves) = 8 Masters + 8 Slaves Total"
	@echo " ========================================================================"
	@echo ""
	@echo " ENVIRONMENT SETUP TARGETS:"
	@echo "   make make_mono_env    - Create monolithic environment in tb_mono/"
	@echo "   make make_cosim_env   - Create co-simulation environment in tb_cosim/"
	@echo ""
	@echo " PARSER/GENERATION TARGETS (advanced):"
	@echo "   make parser           - Generate co-simulation .sv files only"
	@echo "   make cosim_gen        - Generate co-simulation Makefiles only"
	@echo "   make verilator_xml    - Generate Verilator XML only"
	@echo ""
	@echo " UTILITY TARGETS:"
	@echo "   make clean            - Remove all build artifacts"
	@echo "   make help             - Show this help"
	@echo ""
	@echo " GETTING STARTED:"
	@echo "   1. Create an environment:"
	@echo "      make make_mono_env    (for monolithic simulation)"
	@echo "      make make_cosim_env   (for co-simulation)"
	@echo ""
	@echo "   2. Enter the directory and build:"
	@echo "      cd tb_mono  (or tb_cosim)"
	@echo "      make help   (see all options)"
	@echo "      make compile"
	@echo "      make run"
	@echo " ========================================================================"
