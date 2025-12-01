`ifndef AXI_INTERFACE_SV
`define AXI_INTERFACE_SV

interface axi_interface(input logic clk, input logic rst_n);

  // Master signals
  logic [31:0] m_awaddr  = '0;
  logic [2:0]  m_awprot  = '0;
  logic        m_awvalid = '0;
  logic        m_awready = '0;

  logic [31:0] m_wdata  = '0;
  logic [3:0]  m_wstrb  = '0;
  logic        m_wvalid = '0;
  logic        m_wready = '0;

  logic [1:0]  m_bresp  = '0;
  logic        m_bvalid = '0;
  logic        m_bready = '0;

  logic [31:0] m_araddr  = '0;
  logic [2:0]  m_arprot  = '0;
  logic        m_arvalid = '0;
  logic        m_arready = '0;

  logic [31:0] m_rdata  = '0;
  logic [1:0]  m_rresp  = '0;
  logic        m_rvalid = '0;
  logic        m_rready = '0;

  // Slave signals
  logic [31:0] s_awaddr  = '0;
  logic [2:0]  s_awprot  = '0;
  logic        s_awvalid = '0;
  logic        s_awready = '0;

  logic [31:0] s_wdata  = '0;
  logic [3:0]  s_wstrb  = '0;
  logic        s_wvalid = '0;
  logic        s_wready = '0;

  logic [1:0]  s_bresp  = '0;
  logic        s_bvalid = '0;
  logic        s_bready = '0;

  logic [31:0] s_araddr  = '0;
  logic [2:0]  s_arprot  = '0;
  logic        s_arvalid = '0;
  logic        s_arready = '0;

  logic [31:0] s_rdata  = '0;
  logic [1:0]  s_rresp  = '0;
  logic        s_rvalid = '0;
  logic        s_rready = '0;

  // Modports for master side (driver perspective)
  modport master_mp (
    output m_awaddr, m_awprot, m_awvalid,
    input  m_awready,
    output m_wdata, m_wstrb, m_wvalid,
    input  m_wready,
    input  m_bresp, m_bvalid,
    output m_bready,
    output m_araddr, m_arprot, m_arvalid,
    input  m_arready,
    input  m_rdata, m_rresp, m_rvalid,
    output m_rready,
    input  clk, rst_n
  );

  // Modports for slave side (driver perspective)
  modport slave_mp (
    input  s_awaddr, s_awprot, s_awvalid,
    output s_awready,
    input  s_wdata, s_wstrb, s_wvalid,
    output s_wready,
    output s_bresp, s_bvalid,
    input  s_bready,
    input  s_araddr, s_arprot, s_arvalid,
    output s_arready,
    output s_rdata, s_rresp, s_rvalid,
    input  s_rready,
    input  clk, rst_n
  );

`ifdef ENABLE_MONITORS_NEVER
  // ========== AXI BUS MONITORS ==========
  // Master-side write address channel
  always @(posedge clk) begin
    if (m_awvalid && m_awready)
      $display("[%m] @%0t M-AW AWADDR=0x%08h AWPROT=%0d", $time, m_awaddr, m_awprot);
  end

  // Master-side write data channel
  always @(posedge clk) begin
    if (m_wvalid && m_wready)
      $display("[%m] @%0t M-W  WDATA=0x%08h WSTRB=0x%0h", $time, m_wdata, m_wstrb);
  end

  // Master-side write response channel
  always @(posedge clk) begin
    if (m_bvalid && m_bready)
      $display("[%m] @%0t M-B  BRESP=%0d", $time, m_bresp);
  end

  // Master-side read address channel
  always @(posedge clk) begin
    if (m_arvalid && m_arready)
      $display("[%m] @%0t M-AR ARADDR=0x%08h ARPROT=%0d", $time, m_araddr, m_arprot);
  end

  // Master-side read data channel
  always @(posedge clk) begin
    if (m_rvalid && m_rready)
      $display("[%m] @%0t M-R  RDATA=0x%08h RRESP=%0d", $time, m_rdata, m_rresp);
  end

  // Slave-side write address channel
  always @(posedge clk) begin
    if (s_awvalid && s_awready)
      $display("[%m] @%0t S-AW AWADDR=0x%08h AWPROT=%0d", $time, s_awaddr, s_awprot);
  end

  // Slave-side write data channel
  always @(posedge clk) begin
    if (s_wvalid && s_wready)
      $display("[%m] @%0t S-W  WDATA=0x%08h WSTRB=0x%0h", $time, s_wdata, s_wstrb);
  end

  // Slave-side write response channel
  always @(posedge clk) begin
    if (s_bvalid && s_bready)
      $display("[%m] @%0t S-B  BRESP=%0d", $time, s_bresp);
  end

  // Slave-side read address channel
  always @(posedge clk) begin
    if (s_arvalid && s_arready)
      $display("[%m] @%0t S-AR ARADDR=0x%08h ARPROT=%0d", $time, s_araddr, s_arprot);
  end

  // Slave-side read data channel
  always @(posedge clk) begin
    if (s_rvalid && s_rready)
      $display("[%m] @%0t S-R  RDATA=0x%08h RRESP=%0d", $time, s_rdata, s_rresp);
  end
`endif

endinterface

`endif
