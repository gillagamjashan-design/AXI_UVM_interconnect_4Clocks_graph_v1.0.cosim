`ifndef AXI_SLAVE_DRIVER_SV
`define AXI_SLAVE_DRIVER_SV

class axi_slave_driver extends uvm_driver #(axi_transaction);

  `uvm_component_utils(axi_slave_driver)

  virtual axi_interface vif;

  // Memory array (associative array for sparse memory)
  bit [31:0] memory [bit [31:0]];

  // Error injection flag (read from plusarg)
  bit inject_errors = 0;

  function new(string name = "axi_slave_driver", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if(!uvm_config_db#(virtual axi_interface)::get(this, "", "vif", vif))
      `uvm_fatal("NOVIF", "Virtual interface not set for axi_slave_driver")

    // Check for error injection plusarg
    if ($test$plusargs("INJECT_ERRORS")) begin
      inject_errors = 1;
      `uvm_info(get_type_name(), "ERROR INJECTION ENABLED - Slave will corrupt read data (+1)", UVM_LOW)
    end
  endfunction

  virtual task run_phase(uvm_phase phase);
    reset_signals();
    `uvm_info(get_type_name(), "Slave driver run_phase started, responding to interface...", UVM_LOW)
    #1ns;  // Let system stabilize
    // Fork to handle write and read channels concurrently
    fork
      handle_write_channel();
      handle_read_channel();
    join
  endtask

  // Handle write transactions directly from interface (no sequence needed)
  // AXI allows address and data to arrive in any order, so handle them in parallel
  virtual task handle_write_channel();
    bit [31:0] write_addr;
    bit [31:0] write_data;
    forever begin
      // Handle address and data in parallel (AXI allows any order)
      fork
        // Address channel
        begin
          wait(vif.s_awvalid);
          @(posedge vif.clk);
          vif.s_awready <= 1'b1;
          write_addr = vif.s_awaddr;
          @(posedge vif.clk);
          vif.s_awready <= 1'b0;
        end
        // Data channel
        begin
          wait(vif.s_wvalid);
          @(posedge vif.clk);
          vif.s_wready <= 1'b1;
          write_data = vif.s_wdata;
          @(posedge vif.clk);
          vif.s_wready <= 1'b0;
        end
      join

      // Store in memory (after both address and data received)
      memory[write_addr] = write_data;
      `uvm_info(get_type_name(), $sformatf("MEMORY WRITE: addr=0x%08h data=0x%08h", write_addr, write_data), UVM_LOW)

      // Send write response
      @(posedge vif.clk);
      vif.s_bresp  <= 2'b00;  // OKAY
      vif.s_bvalid <= 1'b1;
      while (!vif.s_bready) @(posedge vif.clk);
      @(posedge vif.clk);
      vif.s_bvalid <= 1'b0;
    end
  endtask

  // Handle read transactions directly from interface (no sequence needed)
  virtual task handle_read_channel();
    bit [31:0] read_addr;
    bit [31:0] read_data;
    forever begin
      // Wait for read address valid - check continuously
      vif.s_arready <= 1'b1;  // Always ready to accept read address
      @(posedge vif.clk);
      while (!vif.s_arvalid) @(posedge vif.clk);

      // Capture address
      read_addr = vif.s_araddr;
      @(posedge vif.clk);
      vif.s_arready <= 1'b0;

      // Get data from memory immediately
      if (memory.exists(read_addr)) begin
        read_data = memory[read_addr];
      end else begin
        read_data = 32'h0;
      end

      // Apply error injection if enabled
      if (inject_errors) begin
        read_data = read_data + 1;
        `uvm_info(get_type_name(), $sformatf("ERROR INJECTED: addr=0x%08h corrupted_data=0x%08h", read_addr, read_data), UVM_LOW)
      end

      // Send read response immediately (no extra delay)
      vif.s_rdata  <= read_data;
      vif.s_rresp  <= 2'b00;  // OKAY
      vif.s_rvalid <= 1'b1;
      @(posedge vif.clk);
      while (!vif.s_rready) @(posedge vif.clk);
      @(posedge vif.clk);
      vif.s_rvalid <= 1'b0;
      `uvm_info(get_type_name(), $sformatf("MEMORY READ: addr=0x%08h data=0x%08h", read_addr, read_data), UVM_LOW)
    end
  endtask

  virtual task reset_signals();
    vif.s_awready <= 0;
    vif.s_wready  <= 0;
    vif.s_bresp   <= 0;
    vif.s_bvalid  <= 0;
    vif.s_arready <= 0;
    vif.s_rdata   <= 0;
    vif.s_rresp   <= 0;
    vif.s_rvalid  <= 0;
  endtask

  virtual task drive_response(axi_transaction trans);
    if(trans.trans_type == axi_transaction::WRITE) begin
      drive_write_response(trans);
    end else begin
      drive_read_response(trans);
    end
  endtask

  virtual task drive_write_response(axi_transaction trans);
    bit [31:0] write_addr;
    bit [31:0] write_data;

    fork
      // Accept write address
      begin
        @(posedge vif.clk);
        vif.s_awready <= 1'b1;
        wait(vif.s_awvalid);
        write_addr = vif.s_awaddr;  // Capture address
        @(posedge vif.clk);
        vif.s_awready <= 1'b0;
      end
      // Accept write data
      begin
        @(posedge vif.clk);
        vif.s_wready <= 1'b1;
        wait(vif.s_wvalid);
        write_data = vif.s_wdata;  // Capture data
        @(posedge vif.clk);
        vif.s_wready <= 1'b0;
      end
    join

    // Store data in memory
    memory[write_addr] = write_data;
    `uvm_info(get_type_name(), $sformatf("MEMORY WRITE: addr=0x%08h data=0x%08h", write_addr, write_data), UVM_LOW)

    // Send write response
    repeat(2) @(posedge vif.clk); // Add some delay
    vif.s_bresp  <= 2'b00; // OKAY response
    vif.s_bvalid <= 1'b1;
    wait(vif.s_bready);
    @(posedge vif.clk);
    vif.s_bvalid <= 1'b0;
  endtask

  virtual task drive_read_response(axi_transaction trans);
    bit [31:0] read_addr;
    bit [31:0] read_data;

    // Accept read address
    @(posedge vif.clk);
    vif.s_arready <= 1'b1;
    wait(vif.s_arvalid);
    read_addr = vif.s_araddr;  // Capture address
    @(posedge vif.clk);
    vif.s_arready <= 1'b0;

    // Retrieve data from memory (returns 0 if not written yet)
    if (memory.exists(read_addr)) begin
      read_data = memory[read_addr];
    end else begin
      read_data = 32'h0;  // Uninitialized memory returns 0
      `uvm_info(get_type_name(), $sformatf("READ from uninitialized addr=0x%08h, returning 0x00000000", read_addr), UVM_HIGH)
    end

    // Apply error injection if enabled
    if (inject_errors) begin
      read_data = read_data + 1;  // Corrupt data
      `uvm_info(get_type_name(), $sformatf("ERROR INJECTED: addr=0x%08h corrupted_data=0x%08h", read_addr, read_data), UVM_LOW)
    end

    // Send read data
    repeat(2) @(posedge vif.clk); // Add some delay
    vif.s_rdata  <= read_data;
    vif.s_rresp  <= 2'b00; // OKAY response
    vif.s_rvalid <= 1'b1;
    wait(vif.s_rready);
    @(posedge vif.clk);
    vif.s_rvalid <= 1'b0;
    `uvm_info(get_type_name(), $sformatf("MEMORY READ: addr=0x%08h data=0x%08h", read_addr, read_data), UVM_LOW)
  endtask

endclass

`endif
