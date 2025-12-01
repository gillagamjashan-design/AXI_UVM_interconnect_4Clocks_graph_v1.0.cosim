// Minimal TLM and parameterized classes for Verilator

`ifndef UVM_MINIMAL_TLM_SV
`define UVM_MINIMAL_TLM_SV

// Analysis port - simplified without complex parameterization
class uvm_analysis_port #(type T = uvm_sequence_item) extends uvm_object;
  function new(string name);
    super.new(name);
  endfunction

  function void write(T trans);
    // Simplified - does nothing
  endfunction

  function void connect(uvm_object imp);
    // Simplified connection
  endfunction
endclass

// Analysis export
class uvm_analysis_export #(type T = uvm_sequence_item) extends uvm_object;
  function new(string name);
    super.new(name);
  endfunction
endclass

// Analysis imp base (for custom write functions)
class uvm_analysis_imp #(type T = uvm_sequence_item, type IMP = uvm_component) extends uvm_object;
  local IMP m_imp;

  function new(string name, IMP imp);
    super.new(name);
    m_imp = imp;
  endfunction

  function void write(T trans);
    // Call the imp's write function
    if (m_imp != null) begin
      // Simplified - would normally call m_imp.write(trans)
    end
  endfunction
endclass

// SEQ_ITEM_EXPORT for sequencer
class uvm_seq_item_pull_export #(type REQ = uvm_sequence_item, type RSP = REQ) extends uvm_object;
  function new(string name);
    super.new(name);
  endfunction
endclass

// Sequencer with parameterization - MUST be before port class
// Uses base class TLM methods (item_queue, put_item, get_item, etc.)
class uvm_sequencer #(type REQ = uvm_sequence_item, type RSP = REQ) extends uvm_sequencer_base;
  uvm_seq_item_pull_export#(REQ, RSP) seq_item_export;

  function new(string name, uvm_component parent = null);
    super.new(name, parent);
    seq_item_export = new("seq_item_export");
  endfunction

  // All TLM methods inherited from uvm_sequencer_base
endclass

// SEQ_ITEM_PORT for driver-sequencer connection
class uvm_seq_item_pull_port #(type REQ = uvm_sequence_item, type RSP = REQ) extends uvm_object;
  uvm_sequencer_base m_sequencer_base;  // Base handle for connection (uses base class queue)

  function new(string name);
    super.new(name);
    m_sequencer_base = null;
  endfunction

  function void connect(uvm_sequencer_base sequencer);
    m_sequencer_base = sequencer;
  endfunction

  task get_next_item(output REQ req);
    uvm_sequence_item base_item;
    if (m_sequencer_base != null) begin
      m_sequencer_base.get_item(base_item);
      // Cast from base to typed item
      if (!$cast(req, base_item)) begin
        req = null;
        $display("[ERROR] get_next_item: $cast to typed item failed");
      end
    end else begin
      // Fallback if not connected - just wait
      #10ns;
      req = null;
    end
  endtask

  function void item_done(RSP rsp = null);
    if (m_sequencer_base != null) begin
      m_sequencer_base.signal_item_done();
    end
  endfunction
endclass

// Driver with parameterization
class uvm_driver #(type REQ = uvm_sequence_item, type RSP = REQ) extends uvm_driver_base;
  uvm_seq_item_pull_port#(REQ, RSP) seq_item_port;
  REQ req;
  RSP rsp;

  function new(string name, uvm_component parent = null);
    super.new(name, parent);
    seq_item_port = new("seq_item_port");
  endfunction
endclass

// Sequence with parameterization
class uvm_sequence #(type REQ = uvm_sequence_item, type RSP = REQ) extends uvm_sequence_base;
  REQ req;
  RSP rsp;

  function new(string name = "uvm_sequence");
    super.new(name);
  endfunction

  // Override start to capture sequencer (base class handle)
  virtual task start(uvm_component sequencer);
    uvm_sequencer_base seqr_base;
    // Cast to sequencer base to access TLM methods
    if ($cast(seqr_base, sequencer)) begin
      m_sequencer = seqr_base;
    end else begin
      m_sequencer = null;
    end
    pre_start();
    pre_body();
    body();
    post_body();
    post_start();
  endtask

  task start_item(REQ item);
    req = item;
    // Item is ready, will be sent in finish_item
  endtask

  task finish_item(REQ item);
    uvm_sequencer_base seqr_base;
    // Use base class TLM methods (no $cast needed for sequencer)
    if (m_sequencer != null) begin
      if ($cast(seqr_base, m_sequencer)) begin
        seqr_base.put_item(item);
        seqr_base.wait_for_item_done();
      end else begin
        #10ns;  // Fallback if cast fails
      end
    end else begin
      #10ns;  // Fallback timing if no sequencer
    end
  endtask

  task get_response(output RSP response);
    response = req;  // Response is in the same item (updated by driver)
  endtask
endclass

// Config DB with parameterization simplified
// Uses output instead of ref for compatibility
class uvm_config_db #(type T = int);
  static T db[string];

  static function bit get(uvm_component cntxt, string inst_name, string field_name, output T value);
    string key;
    string context_name;
    string full_path;
    string simplified_path;

    // Get the context component's hierarchical name
    if (cntxt != null)
      context_name = cntxt.get_full_name();
    else
      context_name = "";

    // Build the full hierarchical path
    if (inst_name != "" && context_name != "")
      full_path = {context_name, ".", inst_name};
    else if (inst_name != "")
      full_path = inst_name;
    else
      full_path = context_name;

    // Try with full path + field
    if (full_path != "") begin
      key = {full_path, ".", field_name};
      if (db.exists(key)) begin
        value = db[key];
        return 1;
      end
    end

    // Try just inst_name + field
    if (inst_name != "") begin
      key = {inst_name, ".", field_name};
      if (db.exists(key)) begin
        value = db[key];
        return 1;
      end
    end

    // Try stripping "test." prefix from context
    if (context_name.len() > 5 && context_name.substr(0, 4) == "test.") begin
      simplified_path = context_name.substr(5, context_name.len()-1);
      key = {simplified_path, ".", field_name};
      if (db.exists(key)) begin
        value = db[key];
        return 1;
      end
    end

    // Try to match against wildcard patterns in db
    foreach (db[stored_key]) begin
      // Check if stored_key matches our path with wildcards
      if (match_wildcard(stored_key, full_path, field_name)) begin
        value = db[stored_key];
        return 1;
      end
    end

    // Try wildcard match
    if (db.exists({"*.", field_name})) begin
      value = db[{"*.", field_name}];
      return 1;
    end

    // Try field_name only
    if (db.exists(field_name)) begin
      value = db[field_name];
      return 1;
    end

    return 0;
  endfunction

  // Improved wildcard matching function
  static function bit match_wildcard(string pattern, string path, string field_name);
    string pattern_path, pattern_field;
    int dot_pos;

    // Split pattern into path and field
    dot_pos = -1;
    for (int i = pattern.len() - 1; i >= 0; i--) begin
      if (pattern[i] == ".") begin
        dot_pos = i;
        break;
      end
    end

    if (dot_pos < 0) return 0;

    pattern_path = pattern.substr(0, dot_pos - 1);
    pattern_field = pattern.substr(dot_pos + 1, pattern.len() - 1);

    // Field name must match
    if (pattern_field != field_name) return 0;

    // Check if path matches with wildcards
    if (pattern_path == "*") return 1;

    // Handle pattern with * at both beginning and end: *something*
    if (pattern_path.len() >= 2 && pattern_path[0] == "*" && pattern_path[pattern_path.len()-1] == "*") begin
      string middle = pattern_path.substr(1, pattern_path.len() - 2);
      if (middle.len() == 0) return 1;  // Pattern is just "**"
      // Check if path contains middle substring
      return contains_substring(path, middle);
    end

    // Handle pattern starting with *: *suffix
    if (pattern_path.len() > 0 && pattern_path[0] == "*") begin
      string suffix = pattern_path.substr(1, pattern_path.len() - 1);
      if (suffix.len() == 0) return 1;  // Pattern is just "*"
      // Check if path ends with suffix
      if (path.len() >= suffix.len()) begin
        if (path.substr(path.len() - suffix.len(), path.len() - 1) == suffix)
          return 1;
      end
    end

    // Handle pattern ending with *: prefix*
    if (pattern_path.len() > 0 && pattern_path[pattern_path.len()-1] == "*") begin
      string prefix = pattern_path.substr(0, pattern_path.len() - 2);
      if (prefix.len() == 0) return 1;  // Pattern is just "*"
      // Check if path starts with prefix
      if (path.len() >= prefix.len()) begin
        if (path.substr(0, prefix.len() - 1) == prefix)
          return 1;
      end
    end

    return 0;
  endfunction

  // Helper function to check if haystack contains needle
  static function bit contains_substring(string haystack, string needle);
    int needle_len, haystack_len;
    needle_len = needle.len();
    haystack_len = haystack.len();

    if (needle_len == 0) return 1;
    if (needle_len > haystack_len) return 0;

    // Check all possible positions
    for (int i = 0; i <= haystack_len - needle_len; i++) begin
      if (haystack.substr(i, i + needle_len - 1) == needle)
        return 1;
    end

    return 0;
  endfunction

  static function void set(uvm_component cntxt, string inst_name, string field_name, T value);
    string key;
    if (inst_name == "")
      key = field_name;
    else
      key = {inst_name, ".", field_name};
    db[key] = value;
  endfunction
endclass

// Analysis imp variants (for scoreboard with multiple inputs)
// These replace the uvm_analysis_imp_decl macro
// We need separate classes for each port since they call different write functions

class uvm_analysis_imp_master0 #(type T = uvm_sequence_item, type IMP = uvm_component) extends uvm_object;
  local IMP m_imp;

  function new(string name, IMP imp);
    super.new(name);
    m_imp = imp;
  endfunction

  function void write(T trans);
    m_imp.write_master0(trans);
  endfunction
endclass

class uvm_analysis_imp_master1 #(type T = uvm_sequence_item, type IMP = uvm_component) extends uvm_object;
  local IMP m_imp;

  function new(string name, IMP imp);
    super.new(name);
    m_imp = imp;
  endfunction

  function void write(T trans);
    m_imp.write_master1(trans);
  endfunction
endclass

class uvm_analysis_imp_slave0 #(type T = uvm_sequence_item, type IMP = uvm_component) extends uvm_object;
  local IMP m_imp;

  function new(string name, IMP imp);
    super.new(name);
    m_imp = imp;
  endfunction

  function void write(T trans);
    m_imp.write_slave0(trans);
  endfunction
endclass

class uvm_analysis_imp_slave1 #(type T = uvm_sequence_item, type IMP = uvm_component) extends uvm_object;
  local IMP m_imp;

  function new(string name, IMP imp);
    super.new(name);
    m_imp = imp;
  endfunction

  function void write(T trans);
    m_imp.write_slave1(trans);
  endfunction
endclass

// Additional analysis imp classes for 8-master/8-slave configuration
class uvm_analysis_imp_master2 #(type T = uvm_sequence_item, type IMP = uvm_component) extends uvm_object;
  local IMP m_imp;
  function new(string name, IMP imp);
    super.new(name);
    m_imp = imp;
  endfunction
  function void write(T trans);
    m_imp.write_master2(trans);
  endfunction
endclass

class uvm_analysis_imp_master3 #(type T = uvm_sequence_item, type IMP = uvm_component) extends uvm_object;
  local IMP m_imp;
  function new(string name, IMP imp);
    super.new(name);
    m_imp = imp;
  endfunction
  function void write(T trans);
    m_imp.write_master3(trans);
  endfunction
endclass

class uvm_analysis_imp_master4 #(type T = uvm_sequence_item, type IMP = uvm_component) extends uvm_object;
  local IMP m_imp;
  function new(string name, IMP imp);
    super.new(name);
    m_imp = imp;
  endfunction
  function void write(T trans);
    m_imp.write_master4(trans);
  endfunction
endclass

class uvm_analysis_imp_master5 #(type T = uvm_sequence_item, type IMP = uvm_component) extends uvm_object;
  local IMP m_imp;
  function new(string name, IMP imp);
    super.new(name);
    m_imp = imp;
  endfunction
  function void write(T trans);
    m_imp.write_master5(trans);
  endfunction
endclass

class uvm_analysis_imp_master6 #(type T = uvm_sequence_item, type IMP = uvm_component) extends uvm_object;
  local IMP m_imp;
  function new(string name, IMP imp);
    super.new(name);
    m_imp = imp;
  endfunction
  function void write(T trans);
    m_imp.write_master6(trans);
  endfunction
endclass

class uvm_analysis_imp_master7 #(type T = uvm_sequence_item, type IMP = uvm_component) extends uvm_object;
  local IMP m_imp;
  function new(string name, IMP imp);
    super.new(name);
    m_imp = imp;
  endfunction
  function void write(T trans);
    m_imp.write_master7(trans);
  endfunction
endclass

class uvm_analysis_imp_slave2 #(type T = uvm_sequence_item, type IMP = uvm_component) extends uvm_object;
  local IMP m_imp;
  function new(string name, IMP imp);
    super.new(name);
    m_imp = imp;
  endfunction
  function void write(T trans);
    m_imp.write_slave2(trans);
  endfunction
endclass

class uvm_analysis_imp_slave3 #(type T = uvm_sequence_item, type IMP = uvm_component) extends uvm_object;
  local IMP m_imp;
  function new(string name, IMP imp);
    super.new(name);
    m_imp = imp;
  endfunction
  function void write(T trans);
    m_imp.write_slave3(trans);
  endfunction
endclass

class uvm_analysis_imp_slave4 #(type T = uvm_sequence_item, type IMP = uvm_component) extends uvm_object;
  local IMP m_imp;
  function new(string name, IMP imp);
    super.new(name);
    m_imp = imp;
  endfunction
  function void write(T trans);
    m_imp.write_slave4(trans);
  endfunction
endclass

class uvm_analysis_imp_slave5 #(type T = uvm_sequence_item, type IMP = uvm_component) extends uvm_object;
  local IMP m_imp;
  function new(string name, IMP imp);
    super.new(name);
    m_imp = imp;
  endfunction
  function void write(T trans);
    m_imp.write_slave5(trans);
  endfunction
endclass

class uvm_analysis_imp_slave6 #(type T = uvm_sequence_item, type IMP = uvm_component) extends uvm_object;
  local IMP m_imp;
  function new(string name, IMP imp);
    super.new(name);
    m_imp = imp;
  endfunction
  function void write(T trans);
    m_imp.write_slave6(trans);
  endfunction
endclass

class uvm_analysis_imp_slave7 #(type T = uvm_sequence_item, type IMP = uvm_component) extends uvm_object;
  local IMP m_imp;
  function new(string name, IMP imp);
    super.new(name);
    m_imp = imp;
  endfunction
  function void write(T trans);
    m_imp.write_slave7(trans);
  endfunction
endclass

`endif
