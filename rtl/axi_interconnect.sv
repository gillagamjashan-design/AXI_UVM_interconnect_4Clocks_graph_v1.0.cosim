`ifndef AXI_INTERCONNECT_SV
`define AXI_INTERCONNECT_SV

module axi_interconnect (
  input  logic        clk,
  input  logic        rst_n,

  // Master 0 Interface
  input  logic [31:0] m0_awaddr,
  input  logic [2:0]  m0_awprot,
  input  logic        m0_awvalid,
  output logic        m0_awready,

  input  logic [31:0] m0_wdata,
  input  logic [3:0]  m0_wstrb,
  input  logic        m0_wvalid,
  output logic        m0_wready,

  output logic [1:0]  m0_bresp,
  output logic        m0_bvalid,
  input  logic        m0_bready,

  input  logic [31:0] m0_araddr,
  input  logic [2:0]  m0_arprot,
  input  logic        m0_arvalid,
  output logic        m0_arready,

  output logic [31:0] m0_rdata,
  output logic [1:0]  m0_rresp,
  output logic        m0_rvalid,
  input  logic        m0_rready,

  // Master 1 Interface
  input  logic [31:0] m1_awaddr,
  input  logic [2:0]  m1_awprot,
  input  logic        m1_awvalid,
  output logic        m1_awready,

  input  logic [31:0] m1_wdata,
  input  logic [3:0]  m1_wstrb,
  input  logic        m1_wvalid,
  output logic        m1_wready,

  output logic [1:0]  m1_bresp,
  output logic        m1_bvalid,
  input  logic        m1_bready,

  input  logic [31:0] m1_araddr,
  input  logic [2:0]  m1_arprot,
  input  logic        m1_arvalid,
  output logic        m1_arready,

  output logic [31:0] m1_rdata,
  output logic [1:0]  m1_rresp,
  output logic        m1_rvalid,
  input  logic        m1_rready,

  // Slave 0 Interface (0x0000_0000 - 0x0FFF_FFFF)
  output logic [31:0] s0_awaddr,
  output logic [2:0]  s0_awprot,
  output logic        s0_awvalid,
  input  logic        s0_awready,

  output logic [31:0] s0_wdata,
  output logic [3:0]  s0_wstrb,
  output logic        s0_wvalid,
  input  logic        s0_wready,

  input  logic [1:0]  s0_bresp,
  input  logic        s0_bvalid,
  output logic        s0_bready,

  output logic [31:0] s0_araddr,
  output logic [2:0]  s0_arprot,
  output logic        s0_arvalid,
  input  logic        s0_arready,

  input  logic [31:0] s0_rdata,
  input  logic [1:0]  s0_rresp,
  input  logic        s0_rvalid,
  output logic        s0_rready,

  // Slave 1 Interface (0x1000_0000 - 0x1FFF_FFFF)
  output logic [31:0] s1_awaddr,
  output logic [2:0]  s1_awprot,
  output logic        s1_awvalid,
  input  logic        s1_awready,

  output logic [31:0] s1_wdata,
  output logic [3:0]  s1_wstrb,
  output logic        s1_wvalid,
  input  logic        s1_wready,

  input  logic [1:0]  s1_bresp,
  input  logic        s1_bvalid,
  output logic        s1_bready,

  output logic [31:0] s1_araddr,
  output logic [2:0]  s1_arprot,
  output logic        s1_arvalid,
  input  logic        s1_arready,

  input  logic [31:0] s1_rdata,
  input  logic [1:0]  s1_rresp,
  input  logic        s1_rvalid,
  output logic        s1_rready
);

  // Address decode: bit[28] determines slave (0 = slave0, 1 = slave1)
  logic aw_m0_to_s0, aw_m0_to_s1, aw_m1_to_s0, aw_m1_to_s1;
  logic ar_m0_to_s0, ar_m0_to_s1, ar_m1_to_s0, ar_m1_to_s1;

  // Current master serving each slave (for write response routing)
  typedef enum logic [1:0] {IDLE, MASTER0, MASTER1} master_sel_t;
  master_sel_t s0_aw_master, s1_aw_master;
  master_sel_t s0_ar_master, s1_ar_master;

  // Address decode logic
  always_comb begin
    aw_m0_to_s0 = m0_awvalid && !m0_awaddr[28];
    aw_m0_to_s1 = m0_awvalid && m0_awaddr[28];
    aw_m1_to_s0 = m1_awvalid && !m1_awaddr[28];
    aw_m1_to_s1 = m1_awvalid && m1_awaddr[28];

    ar_m0_to_s0 = m0_arvalid && !m0_araddr[28];
    ar_m0_to_s1 = m0_arvalid && m0_araddr[28];
    ar_m1_to_s0 = m1_arvalid && !m1_araddr[28];
    ar_m1_to_s1 = m1_arvalid && m1_araddr[28];
  end

  // ========== WRITE ADDRESS CHANNEL ==========
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      s0_awaddr  <= '0;
      s0_awprot  <= '0;
      s0_awvalid <= '0;
      s1_awaddr  <= '0;
      s1_awprot  <= '0;
      s1_awvalid <= '0;
      m0_awready <= '0;
      m1_awready <= '0;
      s0_aw_master <= IDLE;
      s1_aw_master <= IDLE;
    end else begin
      // Slave 0 write address channel (priority: M0 > M1)
      if (aw_m0_to_s0) begin
        s0_awaddr  <= m0_awaddr;
        s0_awprot  <= m0_awprot;
        s0_awvalid <= 1'b1;
        m0_awready <= s0_awready;
        m1_awready <= 1'b0;
        if (s0_awready)
          s0_aw_master <= MASTER0;
      end else if (aw_m1_to_s0) begin
        s0_awaddr  <= m1_awaddr;
        s0_awprot  <= m1_awprot;
        s0_awvalid <= 1'b1;
        m0_awready <= 1'b0;
        m1_awready <= s0_awready;
        if (s0_awready)
          s0_aw_master <= MASTER1;
      end else begin
        s0_awvalid <= 1'b0;
        if (!aw_m0_to_s1) m0_awready <= 1'b0;
        if (!aw_m1_to_s1) m1_awready <= 1'b0;
      end

      // Slave 1 write address channel (priority: M0 > M1)
      if (aw_m0_to_s1) begin
        s1_awaddr  <= m0_awaddr;
        s1_awprot  <= m0_awprot;
        s1_awvalid <= 1'b1;
        m0_awready <= s1_awready;
        if (!aw_m1_to_s0) m1_awready <= 1'b0;
        if (s1_awready)
          s1_aw_master <= MASTER0;
      end else if (aw_m1_to_s1) begin
        s1_awaddr  <= m1_awaddr;
        s1_awprot  <= m1_awprot;
        s1_awvalid <= 1'b1;
        if (!aw_m0_to_s0) m0_awready <= 1'b0;
        m1_awready <= s1_awready;
        if (s1_awready)
          s1_aw_master <= MASTER1;
      end else begin
        s1_awvalid <= 1'b0;
      end
    end
  end

  // ========== WRITE DATA CHANNEL ==========
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      s0_wdata  <= '0;
      s0_wstrb  <= '0;
      s0_wvalid <= '0;
      s1_wdata  <= '0;
      s1_wstrb  <= '0;
      s1_wvalid <= '0;
      m0_wready <= '0;
      m1_wready <= '0;
    end else begin
      // Route write data based on current address channel allocation
      if (s0_aw_master == MASTER0 && m0_wvalid) begin
        s0_wdata  <= m0_wdata;
        s0_wstrb  <= m0_wstrb;
        s0_wvalid <= 1'b1;
        m0_wready <= s0_wready;
      end else if (s0_aw_master == MASTER1 && m1_wvalid) begin
        s0_wdata  <= m1_wdata;
        s0_wstrb  <= m1_wstrb;
        s0_wvalid <= 1'b1;
        m1_wready <= s0_wready;
      end else begin
        s0_wvalid <= 1'b0;
      end

      if (s1_aw_master == MASTER0 && m0_wvalid) begin
        s1_wdata  <= m0_wdata;
        s1_wstrb  <= m0_wstrb;
        s1_wvalid <= 1'b1;
        m0_wready <= s1_wready;
      end else if (s1_aw_master == MASTER1 && m1_wvalid) begin
        s1_wdata  <= m1_wdata;
        s1_wstrb  <= m1_wstrb;
        s1_wvalid <= 1'b1;
        m1_wready <= s1_wready;
      end else begin
        s1_wvalid <= 1'b0;
      end
    end
  end

  // ========== WRITE RESPONSE CHANNEL ==========
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      s0_bready <= '0;
      s1_bready <= '0;
      m0_bresp  <= '0;
      m0_bvalid <= '0;
      m1_bresp  <= '0;
      m1_bvalid <= '0;
    end else begin
      // Route write response back to originating master
      if (s0_aw_master == MASTER0) begin
        m0_bresp  <= s0_bresp;
        m0_bvalid <= s0_bvalid;
        s0_bready <= m0_bready;
        // Clear master state after response handshake completes
        if (s0_bvalid && m0_bready)
          s0_aw_master <= IDLE;
      end else if (s0_aw_master == MASTER1) begin
        m1_bresp  <= s0_bresp;
        m1_bvalid <= s0_bvalid;
        s0_bready <= m1_bready;
        // Clear master state after response handshake completes
        if (s0_bvalid && m1_bready)
          s0_aw_master <= IDLE;
      end else begin
        s0_bready <= 1'b0;
        m0_bvalid <= 1'b0;
        m1_bvalid <= 1'b0;
      end

      if (s1_aw_master == MASTER0) begin
        m0_bresp  <= s1_bresp;
        m0_bvalid <= s1_bvalid;
        s1_bready <= m0_bready;
        // Clear master state after response handshake completes
        if (s1_bvalid && m0_bready)
          s1_aw_master <= IDLE;
      end else if (s1_aw_master == MASTER1) begin
        m1_bresp  <= s1_bresp;
        m1_bvalid <= s1_bvalid;
        s1_bready <= m1_bready;
        // Clear master state after response handshake completes
        if (s1_bvalid && m1_bready)
          s1_aw_master <= IDLE;
      end else begin
        s1_bready <= 1'b0;
      end
    end
  end

  // ========== READ ADDRESS CHANNEL ==========
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      s0_araddr  <= '0;
      s0_arprot  <= '0;
      s0_arvalid <= '0;
      s1_araddr  <= '0;
      s1_arprot  <= '0;
      s1_arvalid <= '0;
      m0_arready <= '0;
      m1_arready <= '0;
      s0_ar_master <= IDLE;
      s1_ar_master <= IDLE;
    end else begin
      // Slave 0 read address channel (priority: M0 > M1)
      if (ar_m0_to_s0) begin
        s0_araddr  <= m0_araddr;
        s0_arprot  <= m0_arprot;
        s0_arvalid <= 1'b1;
        m0_arready <= s0_arready;
        m1_arready <= 1'b0;
        if (s0_arready)
          s0_ar_master <= MASTER0;
      end else if (ar_m1_to_s0) begin
        s0_araddr  <= m1_araddr;
        s0_arprot  <= m1_arprot;
        s0_arvalid <= 1'b1;
        m0_arready <= 1'b0;
        m1_arready <= s0_arready;
        if (s0_arready)
          s0_ar_master <= MASTER1;
      end else begin
        s0_arvalid <= 1'b0;
        if (!ar_m0_to_s1) m0_arready <= 1'b0;
        if (!ar_m1_to_s1) m1_arready <= 1'b0;
      end

      // Slave 1 read address channel (priority: M0 > M1)
      if (ar_m0_to_s1) begin
        s1_araddr  <= m0_araddr;
        s1_arprot  <= m0_arprot;
        s1_arvalid <= 1'b1;
        m0_arready <= s1_arready;
        if (!ar_m1_to_s0) m1_arready <= 1'b0;
        if (s1_arready)
          s1_ar_master <= MASTER0;
      end else if (ar_m1_to_s1) begin
        s1_araddr  <= m1_araddr;
        s1_arprot  <= m1_arprot;
        s1_arvalid <= 1'b1;
        if (!ar_m0_to_s0) m0_arready <= 1'b0;
        m1_arready <= s1_arready;
        if (s1_arready)
          s1_ar_master <= MASTER1;
      end else begin
        s1_arvalid <= 1'b0;
      end
    end
  end

  // ========== READ DATA CHANNEL ==========
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      s0_rready <= '0;
      s1_rready <= '0;
      m0_rdata  <= '0;
      m0_rresp  <= '0;
      m0_rvalid <= '0;
      m1_rdata  <= '0;
      m1_rresp  <= '0;
      m1_rvalid <= '0;
    end else begin
      // Route read data back to originating master
      if (s0_ar_master == MASTER0) begin
        m0_rdata  <= s0_rdata;
        m0_rresp  <= s0_rresp;
        m0_rvalid <= s0_rvalid;
        s0_rready <= m0_rready;
        // Clear master state after read response handshake completes
        if (s0_rvalid && m0_rready)
          s0_ar_master <= IDLE;
      end else if (s0_ar_master == MASTER1) begin
        m1_rdata  <= s0_rdata;
        m1_rresp  <= s0_rresp;
        m1_rvalid <= s0_rvalid;
        s0_rready <= m1_rready;
        // Clear master state after read response handshake completes
        if (s0_rvalid && m1_rready)
          s0_ar_master <= IDLE;
      end else begin
        s0_rready <= 1'b0;
        m0_rvalid <= 1'b0;
        m1_rvalid <= 1'b0;
      end

      if (s1_ar_master == MASTER0) begin
        m0_rdata  <= s1_rdata;
        m0_rresp  <= s1_rresp;
        m0_rvalid <= s1_rvalid;
        s1_rready <= m0_rready;
        // Clear master state after read response handshake completes
        if (s1_rvalid && m0_rready)
          s1_ar_master <= IDLE;
      end else if (s1_ar_master == MASTER1) begin
        m1_rdata  <= s1_rdata;
        m1_rresp  <= s1_rresp;
        m1_rvalid <= s1_rvalid;
        s1_rready <= m1_rready;
        // Clear master state after read response handshake completes
        if (s1_rvalid && m1_rready)
          s1_ar_master <= IDLE;
      end else begin
        s1_rready <= 1'b0;
      end
    end
  end

endmodule

`endif
