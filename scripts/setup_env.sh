#!/bin/bash
# Setup AXI_UVM environment
# Source this file: source scripts/setup_env.sh

# Get the absolute path to project root
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
export AXI_UVM_BASE_DIR="$( cd "$SCRIPT_DIR/.." && pwd )"

echo "AXI_UVM environment configured:"
echo "  AXI_UVM_BASE_DIR = $AXI_UVM_BASE_DIR"
