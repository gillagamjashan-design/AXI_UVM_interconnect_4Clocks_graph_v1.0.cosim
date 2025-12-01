# AXI UVM Interconnect Co-Simulation Framework

**High-performance parallel simulation using Verilator and UVM**

[![Status](https://img.shields.io/badge/status-production-green)]()
[![Verilator](https://img.shields.io/badge/verilator-5.029+-blue)]()
[![Performance](https://img.shields.io/badge/overhead-<7%25-brightgreen)]()

---

## Quick Start

### Prerequisites
- Linux (Debian/Ubuntu recommended)
- Verilator 5.029+
- g++ 12+
- Python 3
- SDL2 development libraries

```bash
# Install dependencies (Debian/Ubuntu)
sudo apt-get install verilator g++ python3 libsdl2-dev
```

### Setup

```bash
# 1. Clone repository
git clone <repo_url> AXI_UVM_interconnect_4Clocks.cosim
cd AXI_UVM_interconnect_4Clocks.cosim

# 2. Source environment (REQUIRED - do this once per session)
source setup.sh

# 3. Run quick benchmark
python3 scripts/benchmark.py --run --quick --output-dir first_run

# 4. Check results
cat benchmark_results/first_run/summary.json
```

---

## What Is This?

This project demonstrates **parallel co-simulation** that partitions RTL verification into two processes:

- **EVENT Side**: UVM testbench (event-driven, transaction-level)
- **CYCLE Side**: DUT only (cycle-accurate, maximum performance)

### Key Features

✅ **< 7% Co-Simulation Overhead** - Minimal synchronization cost  
✅ **11.5 KHz Effective Frequency** - Competitive with commercial simulators  
✅ **Real-Time Dashboard** - Graphical monitoring with ImGui  
✅ **Smart Build System** - Build once, run many times  
✅ **Open Source** - Zero licensing costs  

---

## Performance Results

| Configuration | Frequency | Overhead vs. Mono |
|--------------|-----------|------------------|
| **Monolithic** | 12.3 KHz | - (baseline) |
| **Co-Simulation** | 11.5 KHz | **6.5%** ✅ |
| **+ Dashboard** | 10.9 KHz | 11.4% |
| **Aligned Clocks** | 13.1 KHz | +6.5% (speedup!) |

**Hardware**: Lenovo ThinkSystem, Intel Xeon, 64GB RAM  
**Test**: 5000 AXI transactions, 4 asynchronous clocks  

---

## Usage Examples

### Single Test (with Graphics)
```bash
python3 scripts/benchmark.py --run --no-regress \
    --mono-only --graphical --txn 100 \
    --output-dir debug_run
```

### Quick Regression
```bash
python3 scripts/benchmark.py --run --quick --output-dir quick
```

### Full Regression (Parallel)
```bash
python3 scripts/benchmark.py --run --full --jobs 4 --output-dir full
```

### List Tests Before Running
```bash
python3 scripts/benchmark.py --list --full --output-dir test
```

---

## Documentation

📘 **[PROJECT.md](PROJECT.md)** - **Comprehensive documentation (3220 lines, 105 KB)**
  - Executive summary and motivation
  - Complete architecture details
  - Component-by-component breakdown
  - Performance analysis and benchmarks
  - Implementation details
  - Usage guide and examples
  - Troubleshooting
  - Future work

📗 **Quick References**:
  - Setup: See "Quick Start" above
  - Commands: `python3 scripts/benchmark.py --help`
  - Component docs: See `CosimSynchronizer/*/README.md`

---

## Project Statistics

| Metric | Value |
|--------|-------|
| **Total Code** | ~25,000 lines |
| **Documentation** | 3,220 lines (PROJECT.md) |
| **Components** | 5 major (RTL, TB, UVM, Cosim, Dashboard) |
| **Performance** | < 7% overhead, 11.5 KHz |

---

## License

Open Source - [Specify license]

---

**See [PROJECT.md](PROJECT.md) for complete documentation.**
