# tb_mono/Makefile
# Builds a monolithic testbench for performance comparison

VERILATOR = verilator
VERILATOR_FLAGS = --cc --exe --build --main
VERILATOR_FLAGS += -Wall -Wno-DECLFILENAME -Wno-EOFNEWLINE -Wno-WIDTHEXPAND -Wno-BLKSEQ -Wno-WIDTHCONCAT -Wno-SELRANGE
VERILATOR_FLAGS += --timing
VERILATOR_FLAGS += -I../ClockSource -I../Synchronizer -I../DataIO

# Configuration Parameters
DATA_WIDTH ?= 1024
TXN ?= 2000000

# Add DATA_WIDTH define
VERILATOR_FLAGS += +define+DATA_WIDTH=$(DATA_WIDTH)

# Extra flags for debug
VERILATOR_FLAGS_EXTRA ?=

# Plusargs for Verilator executables
PLUSARGS = +max_cycles=$(TXN)

# Conditionally add other plusargs
ifdef ENABLE_DISPLAY
	PLUSARGS += +ENABLE_DISPLAY=$(ENABLE_DISPLAY)
endif

# Source Files
LIB_SV = ../ClockSource/ClockSource.sv
MONO_SV = tb_master.sv dut_slave.sv

# DPI implementation - single unified file
DPI_IMPL = ../Synchronizer/Synchronizer.cpp

# Include paths for C++ headers (relative to obj_* build dirs)
INC_FLAGS = -I../.. -I../../ClockSource -I../../Synchronizer -I../../DataIO

# Link flags for shared memory and semaphores
LDFLAGS = -lrt -lpthread

.PHONY: all clean run build

all: build

build:
	@echo "=== Building Monolithic Testbench (WIDTH=$(DATA_WIDTH)) ==="
	$(VERILATOR) $(VERILATOR_FLAGS) $(VERILATOR_FLAGS_EXTRA) \
		--Mdir obj_mono \
		-CFLAGS "$(INC_FLAGS) -g" \
		-LDFLAGS "$(LDFLAGS)" \
		--top-module tb_master \
		$(MONO_SV) $(LIB_SV) \
		$(DPI_IMPL)
	@echo "=== Monolithic build complete ==="

run: build
	@echo "=== Running Monolithic Test ==="
	./obj_mono/Vtb_master $(PLUSARGS)
	@echo "=== Test Complete ==="

clean:
	rm -rf obj_mono
	rm -f *.vcd

help:
	@echo "Targets:"
	@echo "  all    - Build testbench"
	@echo "  build  - Build testbench"
	@echo "  run    - Build and run test"
	@echo "  clean  - Remove build artifacts"
	@echo ""
	@echo "Configuration (passed as arguments to make):"
	@echo "  TXN=<num>             - Number of transactions to execute (default: 2000000)"
	@echo "  ENABLE_DISPLAY=1      - Enable verbose per-cycle output (default: 0)"
	@echo ""
	@echo "Examples:"
	@echo "  make run"
	@echo "    # Default: 2,000,000 transactions, quiet"
	@echo ""
	@echo "  make run TXN=100000 ENABLE_DISPLAY=1"
	@echo "    # 100,000 transactions, verbose output"
