`ifndef AXI_SCOREBOARD_SV
`define AXI_SCOREBOARD_SV

// Transaction with source ID for tracking
class axi_trans_tracked extends uvm_object;
  axi_transaction trans;
  int master_id;  // Which master sent this transaction

  function new(string name = "axi_trans_tracked");
    super.new(name);
  endfunction
endclass

class axi_scoreboard extends uvm_scoreboard;

  `uvm_component_utils(axi_scoreboard)

  // Analysis exports for 8 masters and 8 slaves (each needs unique type)
  uvm_analysis_imp_master0 #(axi_transaction, axi_scoreboard) master_export_0;
  uvm_analysis_imp_master1 #(axi_transaction, axi_scoreboard) master_export_1;
  uvm_analysis_imp_master2 #(axi_transaction, axi_scoreboard) master_export_2;
  uvm_analysis_imp_master3 #(axi_transaction, axi_scoreboard) master_export_3;
  uvm_analysis_imp_master4 #(axi_transaction, axi_scoreboard) master_export_4;
  uvm_analysis_imp_master5 #(axi_transaction, axi_scoreboard) master_export_5;
  uvm_analysis_imp_master6 #(axi_transaction, axi_scoreboard) master_export_6;
  uvm_analysis_imp_master7 #(axi_transaction, axi_scoreboard) master_export_7;
  uvm_analysis_imp_slave0 #(axi_transaction, axi_scoreboard) slave_export_0;
  uvm_analysis_imp_slave1 #(axi_transaction, axi_scoreboard) slave_export_1;
  uvm_analysis_imp_slave2 #(axi_transaction, axi_scoreboard) slave_export_2;
  uvm_analysis_imp_slave3 #(axi_transaction, axi_scoreboard) slave_export_3;
  uvm_analysis_imp_slave4 #(axi_transaction, axi_scoreboard) slave_export_4;
  uvm_analysis_imp_slave5 #(axi_transaction, axi_scoreboard) slave_export_5;
  uvm_analysis_imp_slave6 #(axi_transaction, axi_scoreboard) slave_export_6;
  uvm_analysis_imp_slave7 #(axi_transaction, axi_scoreboard) slave_export_7;

  // Separate queues for each slave (based on address routing)
  // Each interconnect has 2 slaves, so 8 total slave queues
  axi_trans_tracked slave0_queue[$];  // Interconnect 0, Slave 0
  axi_trans_tracked slave1_queue[$];  // Interconnect 0, Slave 1
  axi_trans_tracked slave2_queue[$];  // Interconnect 1, Slave 0
  axi_trans_tracked slave3_queue[$];  // Interconnect 1, Slave 1
  axi_trans_tracked slave4_queue[$];  // Interconnect 2, Slave 0
  axi_trans_tracked slave5_queue[$];  // Interconnect 2, Slave 1
  axi_trans_tracked slave6_queue[$];  // Interconnect 3, Slave 0
  axi_trans_tracked slave7_queue[$];  // Interconnect 3, Slave 1

  int match_count = 0;
  int mismatch_count = 0;
  int slave0_trans_count = 0;
  int slave1_trans_count = 0;

  function new(string name = "axi_scoreboard", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    master_export_0 = new("master_export_0", this);
    master_export_1 = new("master_export_1", this);
    slave_export_0 = new("slave_export_0", this);
    slave_export_1 = new("slave_export_1", this);
  endfunction

  // Write methods for Masters 0-7
  virtual function void write_master0(axi_transaction trans);
    process_master_trans(trans, 0);
  endfunction

  virtual function void write_master1(axi_transaction trans);
    process_master_trans(trans, 1);
  endfunction

  virtual function void write_master2(axi_transaction trans);
    process_master_trans(trans, 2);
  endfunction

  virtual function void write_master3(axi_transaction trans);
    process_master_trans(trans, 3);
  endfunction

  virtual function void write_master4(axi_transaction trans);
    process_master_trans(trans, 4);
  endfunction

  virtual function void write_master5(axi_transaction trans);
    process_master_trans(trans, 5);
  endfunction

  virtual function void write_master6(axi_transaction trans);
    process_master_trans(trans, 6);
  endfunction

  virtual function void write_master7(axi_transaction trans);
    process_master_trans(trans, 7);
  endfunction

  // Common processing for master transactions
  virtual function void process_master_trans(axi_transaction trans, int master_id);
    axi_trans_tracked tracked;
    bit [31:0] addr;
    int target_slave;

    tracked = new();
    tracked.trans = trans;
    tracked.master_id = master_id;

    // Determine address and target slave based on transaction type
    addr = (trans.trans_type == axi_transaction::WRITE) ? trans.awaddr : trans.araddr;
    target_slave = addr[28] ? 1 : 0;  // bit[28]: 0 = slave0, 1 = slave1

    if (target_slave == 0) begin
      slave0_queue.push_back(tracked);
      `uvm_info(get_type_name(), $sformatf("M%0d -> S0: type=%s addr=0x%08h (Queue size: %0d)",
                master_id, trans.trans_type.name(), addr, slave0_queue.size()), UVM_HIGH)
    end else begin
      slave1_queue.push_back(tracked);
      `uvm_info(get_type_name(), $sformatf("M%0d -> S1: type=%s addr=0x%08h (Queue size: %0d)",
                master_id, trans.trans_type.name(), addr, slave1_queue.size()), UVM_HIGH)
    end
  endfunction

  // Write methods for Slaves 0-7
  virtual function void write_slave0(axi_transaction trans);
    process_slave_trans(trans, 0);
  endfunction

  virtual function void write_slave1(axi_transaction trans);
    process_slave_trans(trans, 1);
  endfunction

  virtual function void write_slave2(axi_transaction trans);
    process_slave_trans(trans, 2);
  endfunction

  virtual function void write_slave3(axi_transaction trans);
    process_slave_trans(trans, 3);
  endfunction

  virtual function void write_slave4(axi_transaction trans);
    process_slave_trans(trans, 4);
  endfunction

  virtual function void write_slave5(axi_transaction trans);
    process_slave_trans(trans, 5);
  endfunction

  virtual function void write_slave6(axi_transaction trans);
    process_slave_trans(trans, 6);
  endfunction

  virtual function void write_slave7(axi_transaction trans);
    process_slave_trans(trans, 7);
  endfunction

  // Common processing for slave transactions
  virtual function void process_slave_trans(axi_transaction trans, int slave_id);
    axi_trans_tracked tracked;
    bit [31:0] addr;

    addr = (trans.trans_type == axi_transaction::WRITE) ? trans.awaddr : trans.araddr;

    // Note: Only handling slave 0 and 1 for now (original 2-slave setup)
    // Slaves 2-7 are not actively checked yet
    if (slave_id == 0) begin
      slave0_trans_count++;
      if(slave0_queue.size() == 0) begin
        `uvm_error(get_type_name(), $sformatf("S0: Transaction received but queue is empty! addr=0x%08h", addr))
        mismatch_count++;
        return;
      end
      tracked = slave0_queue.pop_front();
      `uvm_info(get_type_name(), $sformatf("S0: Checking transaction from M%0d addr=0x%08h",
                tracked.master_id, addr), UVM_HIGH)
    end else if (slave_id == 1) begin
      slave1_trans_count++;
      if(slave1_queue.size() == 0) begin
        `uvm_error(get_type_name(), $sformatf("S1: Transaction received but queue is empty! addr=0x%08h", addr))
        mismatch_count++;
        return;
      end
      tracked = slave1_queue.pop_front();
      `uvm_info(get_type_name(), $sformatf("S1: Checking transaction from M%0d addr=0x%08h",
                tracked.master_id, addr), UVM_HIGH)
    end else begin
      // Slaves 2-7: just return without checking (not actively monitored)
      return;
    end

    if(compare_transactions(tracked.trans, trans, tracked.master_id, slave_id)) begin
      match_count++;
      `uvm_info(get_type_name(), $sformatf("MATCH: M%0d -> S%0d addr=0x%08h (Total matches: %0d)",
                tracked.master_id, slave_id, addr, match_count), UVM_MEDIUM)
    end else begin
      mismatch_count++;
      `uvm_error(get_type_name(), $sformatf("MISMATCH: M%0d -> S%0d addr=0x%08h\nExpected: %s\nReceived: %s",
                 tracked.master_id, slave_id, addr, tracked.trans.sprint(), trans.sprint()))
    end
  endfunction

  virtual function bit compare_transactions(axi_transaction master, axi_transaction slave,
                                           int master_id, int slave_id);
    bit [31:0] master_addr, slave_addr;

    if(master.trans_type != slave.trans_type) begin
      `uvm_error(get_type_name(), $sformatf("Transaction type mismatch: M=%s S=%s",
                 master.trans_type.name(), slave.trans_type.name()))
      return 0;
    end

    if(master.trans_type == axi_transaction::WRITE) begin
      master_addr = master.awaddr;
      slave_addr = slave.awaddr;

      if(master_addr != slave_addr) begin
        `uvm_info(get_type_name(), $sformatf("Write address mismatch: M=0x%08h S=0x%08h",
                  master_addr, slave_addr), UVM_LOW)
        return 0;
      end
      if(master.wdata != slave.wdata) begin
        `uvm_info(get_type_name(), $sformatf("Write data mismatch: M=0x%08h S=0x%08h",
                  master.wdata, slave.wdata), UVM_LOW)
        return 0;
      end
      if(master.wstrb != slave.wstrb) begin
        `uvm_info(get_type_name(), $sformatf("Write strobe mismatch: M=0x%0h S=0x%0h",
                  master.wstrb, slave.wstrb), UVM_LOW)
        return 0;
      end
    end else begin
      master_addr = master.araddr;
      slave_addr = slave.araddr;

      if(master_addr != slave_addr) begin
        `uvm_info(get_type_name(), $sformatf("Read address mismatch: M=0x%08h S=0x%08h",
                  master_addr, slave_addr), UVM_LOW)
        return 0;
      end
      if(master.rdata != slave.rdata) begin
        `uvm_info(get_type_name(), $sformatf("Read data mismatch: M=0x%08h S=0x%08h",
                  master.rdata, slave.rdata), UVM_LOW)
        return 0;
      end
    end

    // Verify address routing is correct
    if(master_addr[28] != slave_id) begin
      `uvm_error(get_type_name(), $sformatf("Routing error: addr=0x%08h routed to S%0d (should be S%0d)",
                 master_addr, slave_id, master_addr[28]))
      return 0;
    end

    return 1;
  endfunction

  virtual function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    `uvm_info(get_type_name(), $sformatf("\n========================================\n" +
                                          "       Scoreboard Report\n" +
                                          "========================================\n" +
                                          "Total Matches:     %0d\n" +
                                          "Total Mismatches:  %0d\n" +
                                          "Slave 0 Trans:     %0d\n" +
                                          "Slave 1 Trans:     %0d\n" +
                                          "S0 Queue Remain:   %0d\n" +
                                          "S1 Queue Remain:   %0d\n" +
                                          "========================================",
              match_count, mismatch_count, slave0_trans_count, slave1_trans_count,
              slave0_queue.size(), slave1_queue.size()), UVM_LOW)

    if(slave0_queue.size() > 0 || slave1_queue.size() > 0) begin
      `uvm_warning(get_type_name(), "Some master transactions were not matched by slaves")
    end

    if(mismatch_count > 0)
      `uvm_error(get_type_name(), "Test FAILED - Mismatches detected")
    else if(match_count > 0)
      `uvm_info(get_type_name(), "Test PASSED - All transactions matched correctly", UVM_LOW)
    else
      `uvm_warning(get_type_name(), "No transactions were checked")
  endfunction

endclass

`endif
