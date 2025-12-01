`ifndef AXI_VIRTUAL_SEQUENCER_SV
`define AXI_VIRTUAL_SEQUENCER_SV

class axi_virtual_sequencer extends uvm_sequencer;

  `uvm_component_utils(axi_virtual_sequencer)

  // Arrays of sequencers for multi-master/multi-slave topology
  axi_master_sequencer master_sequencer[8];  // 8 master sequencers (2 per interconnect x 4 interconnects)
  axi_slave_sequencer slave_sequencer[8];    // 8 slave sequencers (2 per interconnect x 4 interconnects)

  function new(string name = "axi_virtual_sequencer", uvm_component parent = null);
    super.new(name, parent);
  endfunction

endclass

`endif
