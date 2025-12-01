`ifndef AXI_ENV_SV
`define AXI_ENV_SV

class axi_env extends uvm_env;

  `uvm_component_utils(axi_env)

  // Arrays of agents for multi-master/multi-slave topology
  axi_master_agent master_agent[8];  // 8 master agents (2 per interconnect x 4 interconnects)
  axi_slave_agent slave_agent[8];    // 8 slave agents (2 per interconnect x 4 interconnects)

  axi_scoreboard scoreboard;
  axi_virtual_sequencer virtual_sequencer;

  function new(string name = "axi_env", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);

    // Create 8 master agents (2 per interconnect x 4 interconnects)
    for (int i = 0; i < 8; i++) begin
      master_agent[i] = axi_master_agent::create_object($sformatf("master_agent[%0d]", i), this);
      uvm_config_db#(uvm_active_passive_enum)::set(this, $sformatf("master_agent[%0d]", i), "is_active", UVM_ACTIVE);
    end

    // Create 8 slave agents (2 per interconnect x 4 interconnects)
    for (int i = 0; i < 8; i++) begin
      slave_agent[i] = axi_slave_agent::create_object($sformatf("slave_agent[%0d]", i), this);
      uvm_config_db#(uvm_active_passive_enum)::set(this, $sformatf("slave_agent[%0d]", i), "is_active", UVM_ACTIVE);
    end

    // Create scoreboard and virtual sequencer
    scoreboard = axi_scoreboard::create_object("scoreboard", this);
    virtual_sequencer = axi_virtual_sequencer::create_object("virtual_sequencer", this);
  endfunction

  virtual function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);

    // Connect all 8 sequencers to virtual sequencer
    for (int i = 0; i < 8; i++) begin
      virtual_sequencer.master_sequencer[i] = master_agent[i].sequencer;
      virtual_sequencer.slave_sequencer[i] = slave_agent[i].sequencer;
    end

    // Note: Scoreboard connections skipped for 8-master configuration
    // (Would need to expand scoreboard to handle 8 masters and 8 slaves)
  endfunction

endclass

`endif
