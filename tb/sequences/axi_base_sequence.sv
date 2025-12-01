`ifndef AXI_BASE_SEQUENCE_SV
`define AXI_BASE_SEQUENCE_SV

// Base sequence for master
class axi_master_base_sequence extends uvm_sequence #(axi_transaction);

  `uvm_object_utils(axi_master_base_sequence)

  function new(string name = "axi_master_base_sequence");
    super.new(name);
  endfunction

endclass

// Simple write sequence
class axi_write_sequence extends axi_master_base_sequence;

  `uvm_object_utils(axi_write_sequence)

  rand bit [31:0] addr;
  rand bit [31:0] data;

  function new(string name = "axi_write_sequence");
    super.new(name);
  endfunction

  virtual task body();
    axi_transaction trans;
    trans = axi_transaction::create_object("trans");
    start_item(trans);
    // Simplified for Verilator - direct assignment instead of randomize
    trans.trans_type = axi_transaction::WRITE;
    trans.awaddr = addr;
    trans.wdata = data;
    trans.wstrb = 4'hF;  // All bytes valid
    trans.awprot = 0;
    finish_item(trans);
    `uvm_info(get_type_name(), $sformatf("Write sequence executed: addr=0x%0h data=0x%0h", addr, data), UVM_MEDIUM)
  endtask

endclass

// Simple read sequence
class axi_read_sequence extends axi_master_base_sequence;

  `uvm_object_utils(axi_read_sequence)

  rand bit [31:0] addr;
  bit [31:0] data;

  function new(string name = "axi_read_sequence");
    super.new(name);
  endfunction

  virtual task body();
    axi_transaction trans;
    trans = axi_transaction::create_object("trans");
    start_item(trans);
    // Simplified for Verilator - direct assignment instead of randomize
    trans.trans_type = axi_transaction::READ;
    trans.araddr = addr;
    trans.arprot = 0;
    finish_item(trans);
    // Simplified: skip response handling for Verilator
    data = $urandom();  // Dummy data
    `uvm_info(get_type_name(), $sformatf("Read sequence executed: addr=0x%0h", addr), UVM_MEDIUM)
  endtask

endclass

// Write-then-read-back verification sequence with data checking
class axi_write_read_verify_sequence extends axi_master_base_sequence;

  `uvm_object_utils(axi_write_read_verify_sequence)

  rand bit [31:0] addr;
  rand bit [31:0] wdata;
  bit [31:0] rdata;

  int error_count = 0;

  function new(string name = "axi_write_read_verify_sequence");
    super.new(name);
  endfunction

  virtual task body();
    axi_transaction trans;

    // Step 1: Write data
    trans = axi_transaction::create_object("write_trans");
    start_item(trans);
    trans.trans_type = axi_transaction::WRITE;
    trans.awaddr = addr;
    trans.wdata = wdata;
    trans.wstrb = 4'hF;  // All bytes valid
    trans.awprot = 0;
    finish_item(trans);
    `uvm_info(get_type_name(), $sformatf("WRITE: addr=0x%08h data=0x%08h", addr, wdata), UVM_MEDIUM)

    // Wait a bit for write to complete
    #10ns;

    // Step 2: Read back data
    trans = axi_transaction::create_object("read_trans");
    start_item(trans);
    trans.trans_type = axi_transaction::READ;
    trans.araddr = addr;
    trans.arprot = 0;
    finish_item(trans);
    // Read data is already updated in trans.rdata by driver
    rdata = trans.rdata;
    `uvm_info(get_type_name(), $sformatf("READ:  addr=0x%08h data=0x%08h", addr, rdata), UVM_MEDIUM)

    // Step 3: Verify data matches
    if (rdata !== wdata) begin
      error_count++;
      `uvm_error(get_type_name(), $sformatf("DATA MISMATCH at addr=0x%08h: Expected=0x%08h Got=0x%08h", addr, wdata, rdata))
    end else begin
      `uvm_info(get_type_name(), $sformatf("VERIFY PASS: addr=0x%08h data=0x%08h", addr, wdata), UVM_HIGH)
    end
  endtask

endclass

// Base sequence for slave
class axi_slave_base_sequence extends uvm_sequence #(axi_transaction);

  `uvm_object_utils(axi_slave_base_sequence)

  function new(string name = "axi_slave_base_sequence");
    super.new(name);
  endfunction

endclass

// Slave response sequence
class axi_slave_response_sequence extends axi_slave_base_sequence;

  `uvm_object_utils(axi_slave_response_sequence)

  int num_responses = 100;  // Default number of responses - configurable

  function new(string name = "axi_slave_response_sequence");
    super.new(name);
  endfunction

  virtual task body();
    axi_transaction trans;
    `uvm_info(get_type_name(), $sformatf("Slave response sequence starting, will provide %0d responses", num_responses), UVM_LOW)
    repeat(num_responses) begin
      trans = axi_transaction::create_object("trans");
      start_item(trans);
      // Driver will set rdata from memory and responses
      // Just set response codes here
      trans.bresp = 0;  // OKAY
      trans.rresp = 0;  // OKAY
      `uvm_info(get_type_name(), "Sending transaction to slave driver", UVM_HIGH)
      finish_item(trans);
      `uvm_info(get_type_name(), "Transaction sent to slave driver", UVM_HIGH)
    end
    `uvm_info(get_type_name(), $sformatf("Slave response sequence completed %0d responses", num_responses), UVM_LOW)
  endtask

endclass

`endif
