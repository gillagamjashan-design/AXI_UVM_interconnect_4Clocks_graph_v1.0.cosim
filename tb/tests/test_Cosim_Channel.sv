`ifndef TEST_COSIM_CHANNEL_SV
`define TEST_COSIM_CHANNEL_SV

class test_Cosim_Channel extends axi_base_test;

  `uvm_component_utils(test_Cosim_Channel)

  function new(string name = "test_Cosim_Channel", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  // Very small run_phase: generate counter addresses per slave and do only writes
  virtual task run_phase(uvm_phase phase);
    int num_iters;
    // Allow Makefile TXN plusarg to control transaction count
    if (!$value$plusargs("TXN=%d", num_iters)) begin
      num_iters = 1000; // default
    end
    phase.raise_objection(this, "Starting Cosim Channel test");

    // Launch lightweight concurrent writers on all master sequencers
    fork
      for (int m = 0; m < 8; m++) begin
        fork
          // Choose base per target slave (alternating slaves) and increment by 4
          automatic bit [31:0] base_addr = (m % 2) ? 32'h1000_1000 : 32'h0000_1000;
          for (int k = 0; k < num_iters; k++) begin
            axi_write_sequence wr;
            wr = axi_write_sequence::create_object($sformatf("wr_m%0d_k%0d", m, k));
            wr.addr = base_addr + (k * 4);
            wr.data = $urandom();
            // Start is blocking but sequences are minimal (no checks)
            wr.start(env.virtual_sequencer.master_sequencer[m]);
          end
        join
      end
    join

    phase.drop_objection(this, "Ending Cosim Channel test");
    $finish;
  endtask

endclass

`endif
