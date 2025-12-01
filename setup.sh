#!/bin/bash
# AXI UVM Interconnect Co-Simulation Framework
# Environment Setup Script
# Source this file: source setup.sh

# Get absolute path to this script's directory
export AXI_UVM_BASE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "========================================"
echo "AXI UVM Environment Setup"
echo "========================================"
echo "AXI_UVM_BASE_DIR = $AXI_UVM_BASE_DIR"
echo ""
echo "Environment ready!"
echo ""
echo "Quick Start:"
echo "  List tests:  python3 scripts/benchmark.py --list --quick"
echo "  Run tests:   python3 scripts/benchmark.py --run --quick --output-dir mytest"
echo "  Full help:   python3 scripts/benchmark.py --help"
echo "========================================"
