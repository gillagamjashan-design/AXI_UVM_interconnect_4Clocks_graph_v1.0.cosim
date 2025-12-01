#!/bin/bash
# Quick test runner - edit and run
# Usage: ./scripts/runtest.sh list|run

MODE=${1:-run}


# Procedure: run_test mono|cosim graph|no-graph align|no-align testname
run_test() {
    [ "$1" = "mono" ] && ENV="--mono-only" || ENV="--cosim-only"
    [ "$2" = "graph" ] && GRAPH="--graphical" || GRAPH=""
    [ "$3" = "align" ] && ALIGN="--align-clocks" || ALIGN=""
    
    python3 scripts/benchmark.py --${MODE} $ENV $GRAPH $ALIGN --no-regress \
        --txn 5000 --txn-gap 1000 --uvm-verbosity 0 --no-vcd \
        --test-type axi_stress_test --output-dir quick_test --test $4.log
}


# ===== Edit tests below =====

run_test  mono    no-graph  no-align  mono_basic

# run_test  mono    graph     no-align  mono_graph
# run_test  mono    no-graph  align     mono_aligned
# run_test  mono    graph     align     mono_graph_aligned

# run_test  cosim   no-graph  no-align  cosim_basic
# run_test  cosim   graph     no-align  cosim_graph
# run_test  cosim   no-graph  align     cosim_aligned
# run_test  cosim   graph     align     cosim_graph_aligned
