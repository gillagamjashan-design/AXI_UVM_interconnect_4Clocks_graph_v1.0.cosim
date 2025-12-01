`ifndef AXI_VIRTUAL_SEQUENCE_SV
`define AXI_VIRTUAL_SEQUENCE_SV

// Base virtual sequence
class axi_base_virtual_sequence extends uvm_sequence;

  `uvm_object_utils(axi_base_virtual_sequence)
  `uvm_declare_p_sequencer(axi_virtual_sequencer)

  function new(string name = "axi_base_virtual_sequence");
    super.new(name);
  endfunction

  virtual task pre_body();
    if(starting_phase != null)
      starting_phase.raise_objection(this, "Starting virtual sequence");
  endtask

  virtual task post_body();
    if(starting_phase != null)
      starting_phase.drop_objection(this, "Ending virtual sequence");
  endtask

endclass

// Virtual sequence: Simple multi-master test
class axi_simple_vseq extends axi_base_virtual_sequence;

  `uvm_object_utils(axi_simple_vseq)

  function new(string name = "axi_simple_vseq");
    super.new(name);
  endfunction

  virtual task body();
    axi_write_read_verify_sequence wr_rd_seq;
    int error_count = 0;

    `uvm_info(get_type_name(), "========================================", UVM_LOW)
    `uvm_info(get_type_name(), "  SIMPLE SELF-CHECKING TEST", UVM_LOW)
    `uvm_info(get_type_name(), "  6 write-read-verify cycles (3 per master)", UVM_LOW)
    `uvm_info(get_type_name(), "  Address Partitioning:", UVM_LOW)
    `uvm_info(get_type_name(), "    Master 0 -> Slave 0: 0x0000_1000-0x0000_1FFF", UVM_LOW)
    `uvm_info(get_type_name(), "    Master 1 -> Slave 1: 0x1001_1000-0x1001_1FFF", UVM_LOW)
    `uvm_info(get_type_name(), "========================================", UVM_LOW)

    // Slave drivers handle responses independently - no sequences needed

    // Warmup delay
    #50ns;

    // Master 0: Write-read-verify to slave 0 address space (partitioned)
    repeat(3) begin
      wr_rd_seq = axi_write_read_verify_sequence::create_object("wr_rd_seq_m0");
      wr_rd_seq.addr = $urandom_range(32'h0000_1000, 32'h0000_1FFF);  // Master 0, Slave 0 range
      wr_rd_seq.wdata = $urandom();
      wr_rd_seq.start(p_sequencer.master_sequencer[0]);
      error_count += wr_rd_seq.error_count;
    end

    // Master 1: Write-read-verify to slave 1 address space (partitioned)
    repeat(3) begin
      wr_rd_seq = axi_write_read_verify_sequence::create_object("wr_rd_seq_m1");
      wr_rd_seq.addr = $urandom_range(32'h1001_1000, 32'h1001_1FFF);  // Master 1, Slave 1 range
      wr_rd_seq.wdata = $urandom();
      wr_rd_seq.start(p_sequencer.master_sequencer[1]);
      error_count += wr_rd_seq.error_count;
    end

    #200ns;
    `uvm_info(get_type_name(), "========================================", UVM_LOW)
    `uvm_info(get_type_name(), $sformatf("  Total Errors: %0d", error_count), UVM_LOW)
    if (error_count == 0) begin
      `uvm_info(get_type_name(), "  ✓ ALL VERIFICATIONS PASSED!", UVM_LOW)
    end else begin
      `uvm_error(get_type_name(), $sformatf("  ✗ VERIFICATION FAILED - %0d ERRORS", error_count))
    end
    `uvm_info(get_type_name(), "========================================", UVM_LOW)
  endtask

endclass

// Virtual sequence: Burst transactions from both masters
class axi_burst_vseq extends axi_base_virtual_sequence;

  `uvm_object_utils(axi_burst_vseq)

  function new(string name = "axi_burst_vseq");
    super.new(name);
  endfunction

  virtual task body();
    axi_write_sequence wr_seq;
    axi_read_sequence rd_seq;
    bit [31:0] addr_array[10];
    bit [31:0] data_array[10];

    `uvm_info(get_type_name(), "Starting Burst Multi-Master Virtual Sequence", UVM_LOW)

    // Slave drivers handle responses independently - no sequences needed

    // Master 0: Sequential writes to slave 0
    for(int i = 0; i < 10; i++) begin
      addr_array[i] = 32'h0000_1000 + (i * 4);  // Slave 0 address range
      data_array[i] = 32'hDEAD_0000 + i;

      wr_seq = axi_write_sequence::create_object("wr_seq");
      wr_seq.addr = addr_array[i];
      wr_seq.data = data_array[i];
      wr_seq.start(p_sequencer.master_sequencer[0]);
    end

    // Master 1: Sequential writes to slave 1
    for(int i = 0; i < 10; i++) begin
      wr_seq = axi_write_sequence::create_object("wr_seq");
      wr_seq.addr = 32'h1000_1000 + (i * 4);  // Slave 1 address range
      wr_seq.data = 32'hBEEF_0000 + i;
      wr_seq.start(p_sequencer.master_sequencer[1]);
    end

    // Master 0: Read back from slave 0
    for(int i = 0; i < 10; i++) begin
      rd_seq = axi_read_sequence::create_object("rd_seq");
      rd_seq.addr = addr_array[i];
      rd_seq.start(p_sequencer.master_sequencer[0]);
      `uvm_info(get_type_name(), $sformatf("M0->S0 Read %0d: addr=0x%08h expected=0x%08h got=0x%08h",
                i, addr_array[i], data_array[i], rd_seq.data), UVM_MEDIUM)
    end

    // Master 1: Read back from slave 1
    for(int i = 0; i < 10; i++) begin
      rd_seq = axi_read_sequence::create_object("rd_seq");
      rd_seq.addr = 32'h1000_1000 + (i * 4);
      rd_seq.start(p_sequencer.master_sequencer[1]);
      `uvm_info(get_type_name(), $sformatf("M1->S1 Read %0d: addr=0x%08h got=0x%08h",
                i, rd_seq.addr, rd_seq.data), UVM_MEDIUM)
    end

    #200ns;
    `uvm_info(get_type_name(), "Completed Burst Multi-Master Virtual Sequence", UVM_LOW)
  endtask

endclass

// Virtual sequence: Random interleaved transactions from both masters
class axi_random_vseq extends axi_base_virtual_sequence;

  `uvm_object_utils(axi_random_vseq)

  rand int num_transactions;

  constraint c_num_trans { num_transactions inside {[15:25]}; }

  function new(string name = "axi_random_vseq");
    super.new(name);
  endfunction

  virtual task body();
    axi_write_sequence wr_seq;
    axi_read_sequence rd_seq;
    int master_id, slave_id;
    bit [31:0] base_addr;

    `uvm_info(get_type_name(), $sformatf("Starting Random Multi-Master Virtual Sequence with %0d transactions", num_transactions), UVM_LOW)

    // Slave drivers handle responses independently - no sequences needed

    // Random mix of reads and writes from both masters to both slaves
    repeat(num_transactions) begin
      master_id = $urandom_range(0, 1);  // Random master
      slave_id = $urandom_range(0, 1);   // Random slave

      // Calculate address based on target slave
      base_addr = slave_id ? 32'h1000_1000 : 32'h0000_1000;

      if($urandom_range(0, 1)) begin
        // Write transaction
        wr_seq = axi_write_sequence::create_object("wr_seq");
        wr_seq.addr = base_addr + $urandom_range(0, 32'hFFF);
        wr_seq.data = $urandom();
        wr_seq.start(p_sequencer.master_sequencer[master_id]);
        `uvm_info(get_type_name(), $sformatf("M%0d->S%0d WRITE addr=0x%08h data=0x%08h",
                  master_id, slave_id, wr_seq.addr, wr_seq.data), UVM_HIGH)
      end else begin
        // Read transaction
        rd_seq = axi_read_sequence::create_object("rd_seq");
        rd_seq.addr = base_addr + $urandom_range(0, 32'hFFF);
        rd_seq.start(p_sequencer.master_sequencer[master_id]);
        `uvm_info(get_type_name(), $sformatf("M%0d->S%0d READ addr=0x%08h data=0x%08h",
                  master_id, slave_id, rd_seq.addr, rd_seq.data), UVM_HIGH)
      end
    end

    #200ns;
    `uvm_info(get_type_name(), "Completed Random Multi-Master Virtual Sequence", UVM_LOW)
  endtask

endclass

// Virtual sequence: Concurrent traffic from both masters
class axi_concurrent_vseq extends axi_base_virtual_sequence;

  `uvm_object_utils(axi_concurrent_vseq)

  function new(string name = "axi_concurrent_vseq");
    super.new(name);
  endfunction

  virtual task body();
    `uvm_info(get_type_name(), "Starting Concurrent Multi-Master Virtual Sequence", UVM_LOW)

    // Slave drivers handle responses independently - no sequences needed

    // Run transactions on both masters concurrently
    fork
      // Master 0 traffic to both slaves
      begin
        axi_write_sequence wr_seq;
        axi_read_sequence rd_seq;

        repeat(5) begin
          wr_seq = axi_write_sequence::create_object("wr_seq_m0");
          wr_seq.addr = $urandom_range(32'h0000_1000, 32'h0000_1FFF);  // To slave 0
          wr_seq.data = $urandom();
          wr_seq.start(p_sequencer.master_sequencer[0]);
        end

        repeat(5) begin
          wr_seq = axi_write_sequence::create_object("wr_seq_m0");
          wr_seq.addr = $urandom_range(32'h1000_1000, 32'h1000_1FFF);  // To slave 1
          wr_seq.data = $urandom();
          wr_seq.start(p_sequencer.master_sequencer[0]);
        end

        repeat(5) begin
          rd_seq = axi_read_sequence::create_object("rd_seq_m0");
          rd_seq.addr = $urandom_range(32'h0000_1000, 32'h0000_1FFF);  // From slave 0
          rd_seq.start(p_sequencer.master_sequencer[0]);
        end
      end

      // Master 1 traffic to both slaves
      begin
        axi_write_sequence wr_seq;
        axi_read_sequence rd_seq;

        repeat(5) begin
          wr_seq = axi_write_sequence::create_object("wr_seq_m1");
          wr_seq.addr = $urandom_range(32'h1000_1000, 32'h1000_1FFF);  // To slave 1
          wr_seq.data = $urandom();
          wr_seq.start(p_sequencer.master_sequencer[1]);
        end

        repeat(5) begin
          wr_seq = axi_write_sequence::create_object("wr_seq_m1");
          wr_seq.addr = $urandom_range(32'h0000_1000, 32'h0000_1FFF);  // To slave 0
          wr_seq.data = $urandom();
          wr_seq.start(p_sequencer.master_sequencer[1]);
        end

        repeat(5) begin
          rd_seq = axi_read_sequence::create_object("rd_seq_m1");
          rd_seq.addr = $urandom_range(32'h1000_1000, 32'h1000_1FFF);  // From slave 1
          rd_seq.start(p_sequencer.master_sequencer[1]);
        end
      end
    join

    #200ns;
    `uvm_info(get_type_name(), "Completed Concurrent Multi-Master Virtual Sequence", UVM_LOW)
  endtask

endclass

// Virtual sequence: Stress test with configurable transaction count
class axi_stress_vseq extends axi_base_virtual_sequence;

  `uvm_object_utils(axi_stress_vseq)

  int num_transactions = 1000;  // Default, configurable via plusarg

  function new(string name = "axi_stress_vseq");
    super.new(name);
  endfunction

  virtual task body();
    axi_write_read_verify_sequence wr_rd_seq;
    int slave_id;
    bit [31:0] base_addr;
    int error_count[8];  // Error count for each of 8 masters
    int total_errors = 0;
    int txn_gap = 0; // number of clock cycles to wait between transactions
    time gap_t;
    time period;

    // Initialize error counts
    for (int m = 0; m < 8; m++) error_count[m] = 0;

    // Read TXN_GAP plusarg if provided
    if (!$value$plusargs("TXN_GAP=%d", txn_gap)) begin
      txn_gap = 0;
    end

    `uvm_info(get_type_name(), "========================================", UVM_LOW)
    `uvm_info(get_type_name(), "  SELF-CHECKING STRESS TEST (8 MASTERS)", UVM_LOW)
    `uvm_info(get_type_name(), $sformatf("  %0d write-read-verify per master", num_transactions), UVM_LOW)
    `uvm_info(get_type_name(), $sformatf("  Total: %0d transactions (write+read)", num_transactions * 16), UVM_LOW)
    `uvm_info(get_type_name(), "  Address Partitioning (each master accesses 2 slaves):", UVM_LOW)
    `uvm_info(get_type_name(), "    Master 0 -> Slave 0: 0x0000_xxxx, Slave 1: 0x1000_xxxx", UVM_LOW)
    `uvm_info(get_type_name(), "    Master 1 -> Slave 0: 0x0001_xxxx, Slave 1: 0x1001_xxxx", UVM_LOW)
    `uvm_info(get_type_name(), "    Master 2 -> Slave 2: 0x0002_xxxx, Slave 3: 0x1002_xxxx", UVM_LOW)
    `uvm_info(get_type_name(), "    Master 3 -> Slave 2: 0x0003_xxxx, Slave 3: 0x1003_xxxx", UVM_LOW)
    `uvm_info(get_type_name(), "    Master 4 -> Slave 4: 0x0004_xxxx, Slave 5: 0x1004_xxxx", UVM_LOW)
    `uvm_info(get_type_name(), "    Master 5 -> Slave 4: 0x0005_xxxx, Slave 5: 0x1005_xxxx", UVM_LOW)
    `uvm_info(get_type_name(), "    Master 6 -> Slave 6: 0x0006_xxxx, Slave 7: 0x1006_xxxx", UVM_LOW)
    `uvm_info(get_type_name(), "    Master 7 -> Slave 6: 0x0007_xxxx, Slave 7: 0x1007_xxxx", UVM_LOW)
    `uvm_info(get_type_name(), "========================================", UVM_LOW)

    // Warmup delay
    #50ns;

    // Run concurrent self-checking traffic from all 8 masters
    fork
      // Master 0 thread
      begin
        for (int i = 0; i < num_transactions; i++) begin
          slave_id = $urandom_range(0, 1);
          base_addr = slave_id ? 32'h1000_0000 : 32'h0000_0000;
          base_addr += $urandom_range(0, 32'hFFFF);

          wr_rd_seq = axi_write_read_verify_sequence::create_object("wr_rd_seq_m0");
          wr_rd_seq.addr = base_addr;
          wr_rd_seq.wdata = $urandom();
          wr_rd_seq.start(p_sequencer.master_sequencer[0]);
          error_count[0] += wr_rd_seq.error_count;

          // Optional transaction gap (in clk cycles for this master - clk0: 10ns)
          if (txn_gap > 0) begin
            period = 10ns;
            gap_t = txn_gap * period;
            #gap_t;
          end

          if ((i + 1) % 100 == 0)
            `uvm_info(get_type_name(), $sformatf("Master 0: %0d/%0d verify cycles (Errors: %0d)", i+1, num_transactions, error_count[0]), UVM_MEDIUM)
        end
        `uvm_info(get_type_name(), $sformatf("Master 0 completed %0d verify cycles - Total Errors: %0d", num_transactions, error_count[0]), UVM_LOW)
      end

      // Master 1 thread
      begin
        for (int i = 0; i < num_transactions; i++) begin
          slave_id = $urandom_range(0, 1);
          base_addr = slave_id ? 32'h1001_0000 : 32'h0001_0000;
          base_addr += $urandom_range(0, 32'hFFFF);

          wr_rd_seq = axi_write_read_verify_sequence::create_object("wr_rd_seq_m1");
          wr_rd_seq.addr = base_addr;
          wr_rd_seq.wdata = $urandom();
          wr_rd_seq.start(p_sequencer.master_sequencer[1]);
          error_count[1] += wr_rd_seq.error_count;

          // Optional transaction gap (in clk cycles for this master - clk0: 10ns)
          if (txn_gap > 0) begin
            period = 10ns;
            gap_t = txn_gap * period;
            #gap_t;
          end

          if ((i + 1) % 100 == 0)
            `uvm_info(get_type_name(), $sformatf("Master 1: %0d/%0d verify cycles (Errors: %0d)", i+1, num_transactions, error_count[1]), UVM_MEDIUM)
        end
        `uvm_info(get_type_name(), $sformatf("Master 1 completed %0d verify cycles - Total Errors: %0d", num_transactions, error_count[1]), UVM_LOW)
      end

      // Master 2 thread
      begin
        for (int i = 0; i < num_transactions; i++) begin
          slave_id = $urandom_range(0, 1);
          base_addr = slave_id ? 32'h1002_0000 : 32'h0002_0000;
          base_addr += $urandom_range(0, 32'hFFFF);

          wr_rd_seq = axi_write_read_verify_sequence::create_object("wr_rd_seq_m2");
          wr_rd_seq.addr = base_addr;
          wr_rd_seq.wdata = $urandom();
          wr_rd_seq.start(p_sequencer.master_sequencer[2]);
          error_count[2] += wr_rd_seq.error_count;

          // Optional transaction gap (clk1: 20ns)
          if (txn_gap > 0) begin
            period = 20ns;
            gap_t = txn_gap * period;
            #gap_t;
          end

          if ((i + 1) % 100 == 0)
            `uvm_info(get_type_name(), $sformatf("Master 2: %0d/%0d verify cycles (Errors: %0d)", i+1, num_transactions, error_count[2]), UVM_MEDIUM)
        end
        `uvm_info(get_type_name(), $sformatf("Master 2 completed %0d verify cycles - Total Errors: %0d", num_transactions, error_count[2]), UVM_LOW)
      end

      // Master 3 thread
      begin
        for (int i = 0; i < num_transactions; i++) begin
          slave_id = $urandom_range(0, 1);
          base_addr = slave_id ? 32'h1003_0000 : 32'h0003_0000;
          base_addr += $urandom_range(0, 32'hFFFF);

          wr_rd_seq = axi_write_read_verify_sequence::create_object("wr_rd_seq_m3");
          wr_rd_seq.addr = base_addr;
          wr_rd_seq.wdata = $urandom();
          wr_rd_seq.start(p_sequencer.master_sequencer[3]);
          error_count[3] += wr_rd_seq.error_count;

          // Optional transaction gap (clk1: 20ns)
          if (txn_gap > 0) begin
            period = 20ns;
            gap_t = txn_gap * period;
            #gap_t;
          end

          if ((i + 1) % 100 == 0)
            `uvm_info(get_type_name(), $sformatf("Master 3: %0d/%0d verify cycles (Errors: %0d)", i+1, num_transactions, error_count[3]), UVM_MEDIUM)
        end
        `uvm_info(get_type_name(), $sformatf("Master 3 completed %0d verify cycles - Total Errors: %0d", num_transactions, error_count[3]), UVM_LOW)
      end

      // Master 4 thread
      begin
        for (int i = 0; i < num_transactions; i++) begin
          slave_id = $urandom_range(0, 1);
          base_addr = slave_id ? 32'h1004_0000 : 32'h0004_0000;
          base_addr += $urandom_range(0, 32'hFFFF);

          wr_rd_seq = axi_write_read_verify_sequence::create_object("wr_rd_seq_m4");
          wr_rd_seq.addr = base_addr;
          wr_rd_seq.wdata = $urandom();
          wr_rd_seq.start(p_sequencer.master_sequencer[4]);
          error_count[4] += wr_rd_seq.error_count;

          // Optional transaction gap (clk2: 8ns)
          if (txn_gap > 0) begin
            period = 8ns;
            gap_t = txn_gap * period;
            #gap_t;
          end

          if ((i + 1) % 100 == 0)
            `uvm_info(get_type_name(), $sformatf("Master 4: %0d/%0d verify cycles (Errors: %0d)", i+1, num_transactions, error_count[4]), UVM_MEDIUM)
        end
        `uvm_info(get_type_name(), $sformatf("Master 4 completed %0d verify cycles - Total Errors: %0d", num_transactions, error_count[4]), UVM_LOW)
      end

      // Master 5 thread
      begin
        for (int i = 0; i < num_transactions; i++) begin
          slave_id = $urandom_range(0, 1);
          base_addr = slave_id ? 32'h1005_0000 : 32'h0005_0000;
          base_addr += $urandom_range(0, 32'hFFFF);

          wr_rd_seq = axi_write_read_verify_sequence::create_object("wr_rd_seq_m5");
          wr_rd_seq.addr = base_addr;
          wr_rd_seq.wdata = $urandom();
          wr_rd_seq.start(p_sequencer.master_sequencer[5]);
          error_count[5] += wr_rd_seq.error_count;

          // Optional transaction gap (clk2: 8ns)
          if (txn_gap > 0) begin
            period = 8ns;
            gap_t = txn_gap * period;
            #gap_t;
          end

          if ((i + 1) % 100 == 0)
            `uvm_info(get_type_name(), $sformatf("Master 5: %0d/%0d verify cycles (Errors: %0d)", i+1, num_transactions, error_count[5]), UVM_MEDIUM)
        end
        `uvm_info(get_type_name(), $sformatf("Master 5 completed %0d verify cycles - Total Errors: %0d", num_transactions, error_count[5]), UVM_LOW)
      end

      // Master 6 thread
      begin
        for (int i = 0; i < num_transactions; i++) begin
          slave_id = $urandom_range(0, 1);
          base_addr = slave_id ? 32'h1006_0000 : 32'h0006_0000;
          base_addr += $urandom_range(0, 32'hFFFF);

          wr_rd_seq = axi_write_read_verify_sequence::create_object("wr_rd_seq_m6");
          wr_rd_seq.addr = base_addr;
          wr_rd_seq.wdata = $urandom();
          wr_rd_seq.start(p_sequencer.master_sequencer[6]);
          error_count[6] += wr_rd_seq.error_count;

          // Optional transaction gap (clk3: 12ns)
          if (txn_gap > 0) begin
            period = 12ns;
            gap_t = txn_gap * period;
            #gap_t;
          end

          if ((i + 1) % 100 == 0)
            `uvm_info(get_type_name(), $sformatf("Master 6: %0d/%0d verify cycles (Errors: %0d)", i+1, num_transactions, error_count[6]), UVM_MEDIUM)
        end
        `uvm_info(get_type_name(), $sformatf("Master 6 completed %0d verify cycles - Total Errors: %0d", num_transactions, error_count[6]), UVM_LOW)
      end

      // Master 7 thread
      begin
        for (int i = 0; i < num_transactions; i++) begin
          slave_id = $urandom_range(0, 1);
          base_addr = slave_id ? 32'h1007_0000 : 32'h0007_0000;
          base_addr += $urandom_range(0, 32'hFFFF);

          wr_rd_seq = axi_write_read_verify_sequence::create_object("wr_rd_seq_m7");
          wr_rd_seq.addr = base_addr;
          wr_rd_seq.wdata = $urandom();
          wr_rd_seq.start(p_sequencer.master_sequencer[7]);
          error_count[7] += wr_rd_seq.error_count;

          // Optional transaction gap (clk3: 12ns)
          if (txn_gap > 0) begin
            period = 12ns;
            gap_t = txn_gap * period;
            #gap_t;
          end

          if ((i + 1) % 100 == 0)
            `uvm_info(get_type_name(), $sformatf("Master 7: %0d/%0d verify cycles (Errors: %0d)", i+1, num_transactions, error_count[7]), UVM_MEDIUM)
        end
        `uvm_info(get_type_name(), $sformatf("Master 7 completed %0d verify cycles - Total Errors: %0d", num_transactions, error_count[7]), UVM_LOW)
      end
    join

    #2us;  // Let pending transactions complete

    // Calculate total errors
    for (int m = 0; m < 8; m++) total_errors += error_count[m];

    // Final report
    `uvm_info(get_type_name(), "========================================", UVM_LOW)
    `uvm_info(get_type_name(), "  STRESS TEST COMPLETED (8 MASTERS)", UVM_LOW)
    `uvm_info(get_type_name(), $sformatf("  Total Verify Cycles: %0d", num_transactions * 8), UVM_LOW)
    `uvm_info(get_type_name(), $sformatf("  Total Transactions: %0d (write+read)", num_transactions * 16), UVM_LOW)
    for (int m = 0; m < 8; m++)
      `uvm_info(get_type_name(), $sformatf("  Master %0d Errors: %0d", m, error_count[m]), UVM_LOW)
    `uvm_info(get_type_name(), $sformatf("  Total Errors: %0d", total_errors), UVM_LOW)

    if (total_errors == 0) begin
      `uvm_info(get_type_name(), "  ✓ ALL VERIFICATIONS PASSED!", UVM_LOW)
    end else begin
      `uvm_error(get_type_name(), $sformatf("  ✗ VERIFICATION FAILED - %0d ERRORS", total_errors))
    end
    `uvm_info(get_type_name(), "========================================", UVM_LOW)
  endtask

endclass

`endif
