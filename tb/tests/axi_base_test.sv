`ifndef AXI_BASE_TEST_SV
`define AXI_BASE_TEST_SV

class axi_base_test extends uvm_test;

  `uvm_component_utils(axi_base_test)

  axi_env env;

  function new(string name = "axi_base_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    env = axi_env::create_object("env", this);
  endfunction

  virtual function void end_of_elaboration_phase(uvm_phase phase);
    super.end_of_elaboration_phase(phase);
    this.print_topology();
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this, "Starting test");
    `uvm_info(get_type_name(), "Test running...", UVM_LOW)
    #1us;
    phase.drop_objection(this, "Ending test");
  endtask

endclass

// Test using simple virtual sequence (updated for multi-master)
class axi_simple_test extends axi_base_test;

  `uvm_component_utils(axi_simple_test)

  function new(string name = "axi_simple_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    axi_simple_vseq vseq;
    vseq = axi_simple_vseq::create_object("vseq");
    vseq.starting_phase = phase;
    vseq.start(env.virtual_sequencer);
    // Wait for transactions to complete (increased for write-read-verify)
    #1us;
    `uvm_info(get_type_name(), "Simple test completed successfully", UVM_LOW)
    $finish;
  endtask

endclass

// Test using burst virtual sequence (updated for multi-master)
class axi_burst_test extends axi_base_test;

  `uvm_component_utils(axi_burst_test)

  function new(string name = "axi_burst_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    axi_burst_vseq vseq;
    vseq = axi_burst_vseq::create_object("vseq");
    vseq.starting_phase = phase;
    vseq.start(env.virtual_sequencer);
    // Wait for transactions to complete
    #1us;
    `uvm_info(get_type_name(), "Burst test completed successfully", UVM_LOW)
    $finish;
  endtask

endclass

// Test using random virtual sequence (updated for multi-master)
class axi_random_test extends axi_base_test;

  `uvm_component_utils(axi_random_test)

  function new(string name = "axi_random_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    axi_random_vseq vseq;
    vseq = axi_random_vseq::create_object("vseq");
    vseq.starting_phase = phase;
    vseq.start(env.virtual_sequencer);
    // Wait for transactions to complete
    #1us;
    `uvm_info(get_type_name(), "Random test completed successfully", UVM_LOW)
    $finish;
  endtask

endclass

// Test running multiple virtual sequences sequentially
class axi_multi_vseq_test extends axi_base_test;

  `uvm_component_utils(axi_multi_vseq_test)

  function new(string name = "axi_multi_vseq_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    axi_simple_vseq simple_vseq;
    axi_burst_vseq burst_vseq;
    axi_random_vseq random_vseq;

    phase.raise_objection(this, "Starting multi-vseq test");

    `uvm_info(get_type_name(), "Running Simple Virtual Sequence", UVM_LOW)
    simple_vseq = axi_simple_vseq::create_object("simple_vseq");
    simple_vseq.start(env.virtual_sequencer);

    `uvm_info(get_type_name(), "Running Burst Virtual Sequence", UVM_LOW)
    burst_vseq = axi_burst_vseq::create_object("burst_vseq");
    burst_vseq.start(env.virtual_sequencer);

    `uvm_info(get_type_name(), "Running Random Virtual Sequence", UVM_LOW)
    random_vseq = axi_random_vseq::create_object("random_vseq");
    random_vseq.start(env.virtual_sequencer);

    #1us;
    `uvm_info(get_type_name(), "Multi-vseq test completed successfully", UVM_LOW)
    phase.drop_objection(this, "Ending multi-vseq test");
    $finish;
  endtask

endclass

// New test for interconnect with concurrent traffic
class axi_interconnect_test extends axi_base_test;

  `uvm_component_utils(axi_interconnect_test)

  function new(string name = "axi_interconnect_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    axi_simple_vseq simple_vseq;
    axi_concurrent_vseq concurrent_vseq;
    axi_burst_vseq burst_vseq;
    axi_random_vseq random_vseq;

    phase.raise_objection(this, "Starting interconnect test");

    `uvm_info(get_type_name(), "========================================", UVM_LOW)
    `uvm_info(get_type_name(), "  AXI Interconnect Verification Test", UVM_LOW)
    `uvm_info(get_type_name(), "  2 Masters x 2 Slaves", UVM_LOW)
    `uvm_info(get_type_name(), "========================================", UVM_LOW)

    // Phase 1: Simple sequential traffic
    `uvm_info(get_type_name(), "\n[Phase 1] Simple Sequential Traffic Test", UVM_LOW)
    simple_vseq = axi_simple_vseq::create_object("simple_vseq");
    simple_vseq.start(env.virtual_sequencer);
    #100ns;

    // Phase 2: Concurrent traffic from both masters
    `uvm_info(get_type_name(), "\n[Phase 2] Concurrent Multi-Master Traffic Test", UVM_LOW)
    concurrent_vseq = axi_concurrent_vseq::create_object("concurrent_vseq");
    concurrent_vseq.start(env.virtual_sequencer);
    #100ns;

    // Phase 3: Burst transactions
    `uvm_info(get_type_name(), "\n[Phase 3] Burst Transaction Test", UVM_LOW)
    burst_vseq = axi_burst_vseq::create_object("burst_vseq");
    burst_vseq.start(env.virtual_sequencer);
    #100ns;

    // Phase 4: Random interleaved traffic
    `uvm_info(get_type_name(), "\n[Phase 4] Random Interleaved Traffic Test", UVM_LOW)
    random_vseq = axi_random_vseq::create_object("random_vseq");
    random_vseq.start(env.virtual_sequencer);
    #100ns;

    `uvm_info(get_type_name(), "\n========================================", UVM_LOW)
    `uvm_info(get_type_name(), "  All Test Phases Complete", UVM_LOW)
    `uvm_info(get_type_name(), "========================================", UVM_LOW)

    #1us;
    `uvm_info(get_type_name(), "Interconnect test completed successfully", UVM_LOW)
    phase.drop_objection(this, "Ending interconnect test");
    $finish;
  endtask

endclass

// Stress test with configurable transaction count
class axi_stress_test extends axi_base_test;

  `uvm_component_utils(axi_stress_test)

  function new(string name = "axi_stress_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    axi_stress_vseq stress_vseq;
    int txn_count;

    // Get transaction count from plusarg, default 1000
    if (!$value$plusargs("TXN=%d", txn_count)) begin
      txn_count = 1000;
    end

    `uvm_info(get_type_name(), "========================================", UVM_LOW)
    `uvm_info(get_type_name(), "  AXI Interconnect Stress Test", UVM_LOW)
    `uvm_info(get_type_name(), $sformatf("  %0d transactions per master", txn_count), UVM_LOW)
    `uvm_info(get_type_name(), $sformatf("  Total: %0d transactions", txn_count * 2), UVM_LOW)
    `uvm_info(get_type_name(), "  Both masters active", UVM_LOW)
    `uvm_info(get_type_name(), "  Both slaves active", UVM_LOW)
    `uvm_info(get_type_name(), "========================================", UVM_LOW)

    stress_vseq = axi_stress_vseq::create_object("stress_vseq");
    stress_vseq.num_transactions = txn_count;
    stress_vseq.starting_phase = phase;
    stress_vseq.start(env.virtual_sequencer);

    // Wait for all transactions to complete
    #10us;
    `uvm_info(get_type_name(), "Stress test completed successfully", UVM_LOW)
    $finish;
  endtask

endclass

`endif
