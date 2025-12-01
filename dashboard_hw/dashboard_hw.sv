`ifndef DASHBOARD_HW_SV
`define DASHBOARD_HW_SV
`define DASH_BOARD

//==============================================================================
// Hardware Dashboard Module - Clean Implementation
//==============================================================================
// Features:
// 1. Sends timescale info to C++ at initialization
// 2. Sends ~100 clock edges (pos+neg) for frequency calculation
// 3. C++ calculates period from 10 consecutive posedges
// 4. All time values converted to nanoseconds in C++
// 5. Displays clock frequencies in MHz and sim time in ns
//==============================================================================

module dashboard_hw;

  //============================================================================
  // XMR to DUT signals
  //============================================================================
  
  logic clk0, clk1, clk2, clk3;
  logic rst_n0, rst_n1, rst_n2, rst_n3;

  // Master 0-7 AXI signals
  logic [31:0] m0_awaddr, m1_awaddr, m2_awaddr, m3_awaddr, m4_awaddr, m5_awaddr, m6_awaddr, m7_awaddr;
  logic [2:0]  m0_awprot, m1_awprot, m2_awprot, m3_awprot, m4_awprot, m5_awprot, m6_awprot, m7_awprot;
  logic        m0_awvalid, m1_awvalid, m2_awvalid, m3_awvalid, m4_awvalid, m5_awvalid, m6_awvalid, m7_awvalid;
  logic        m0_awready, m1_awready, m2_awready, m3_awready, m4_awready, m5_awready, m6_awready, m7_awready;
  logic [31:0] m0_wdata, m1_wdata, m2_wdata, m3_wdata, m4_wdata, m5_wdata, m6_wdata, m7_wdata;
  logic [3:0]  m0_wstrb, m1_wstrb, m2_wstrb, m3_wstrb, m4_wstrb, m5_wstrb, m6_wstrb, m7_wstrb;
  logic        m0_wvalid, m1_wvalid, m2_wvalid, m3_wvalid, m4_wvalid, m5_wvalid, m6_wvalid, m7_wvalid;
  logic        m0_wready, m1_wready, m2_wready, m3_wready, m4_wready, m5_wready, m6_wready, m7_wready;
  logic [1:0]  m0_bresp, m1_bresp, m2_bresp, m3_bresp, m4_bresp, m5_bresp, m6_bresp, m7_bresp;
  logic        m0_bvalid, m1_bvalid, m2_bvalid, m3_bvalid, m4_bvalid, m5_bvalid, m6_bvalid, m7_bvalid;
  logic        m0_bready, m1_bready, m2_bready, m3_bready, m4_bready, m5_bready, m6_bready, m7_bready;
  logic [31:0] m0_araddr, m1_araddr, m2_araddr, m3_araddr, m4_araddr, m5_araddr, m6_araddr, m7_araddr;
  logic [2:0]  m0_arprot, m1_arprot, m2_arprot, m3_arprot, m4_arprot, m5_arprot, m6_arprot, m7_arprot;
  logic        m0_arvalid, m1_arvalid, m2_arvalid, m3_arvalid, m4_arvalid, m5_arvalid, m6_arvalid, m7_arvalid;
  logic        m0_arready, m1_arready, m2_arready, m3_arready, m4_arready, m5_arready, m6_arready, m7_arready;
  logic [31:0] m0_rdata, m1_rdata, m2_rdata, m3_rdata, m4_rdata, m5_rdata, m6_rdata, m7_rdata;
  logic [1:0]  m0_rresp, m1_rresp, m2_rresp, m3_rresp, m4_rresp, m5_rresp, m6_rresp, m7_rresp;
  logic        m0_rvalid, m1_rvalid, m2_rvalid, m3_rvalid, m4_rvalid, m5_rvalid, m6_rvalid, m7_rvalid;
  logic        m0_rready, m1_rready, m2_rready, m3_rready, m4_rready, m5_rready, m6_rready, m7_rready;

  // Slave 0-7 AXI signals (similar pattern)
  logic [31:0] s0_awaddr, s1_awaddr, s2_awaddr, s3_awaddr, s4_awaddr, s5_awaddr, s6_awaddr, s7_awaddr;
  logic [2:0]  s0_awprot, s1_awprot, s2_awprot, s3_awprot, s4_awprot, s5_awprot, s6_awprot, s7_awprot;
  logic        s0_awvalid, s1_awvalid, s2_awvalid, s3_awvalid, s4_awvalid, s5_awvalid, s6_awvalid, s7_awvalid;
  logic        s0_awready, s1_awready, s2_awready, s3_awready, s4_awready, s5_awready, s6_awready, s7_awready;
  logic [31:0] s0_wdata, s1_wdata, s2_wdata, s3_wdata, s4_wdata, s5_wdata, s6_wdata, s7_wdata;
  logic [3:0]  s0_wstrb, s1_wstrb, s2_wstrb, s3_wstrb, s4_wstrb, s5_wstrb, s6_wstrb, s7_wstrb;
  logic        s0_wvalid, s1_wvalid, s2_wvalid, s3_wvalid, s4_wvalid, s5_wvalid, s6_wvalid, s7_wvalid;
  logic        s0_wready, s1_wready, s2_wready, s3_wready, s4_wready, s5_wready, s6_wready, s7_wready;
  logic [1:0]  s0_bresp, s1_bresp, s2_bresp, s3_bresp, s4_bresp, s5_bresp, s6_bresp, s7_bresp;
  logic        s0_bvalid, s1_bvalid, s2_bvalid, s3_bvalid, s4_bvalid, s5_bvalid, s6_bvalid, s7_bvalid;
  logic        s0_bready, s1_bready, s2_bready, s3_bready, s4_bready, s5_bready, s6_bready, s7_bready;
  logic [31:0] s0_araddr, s1_araddr, s2_araddr, s3_araddr, s4_araddr, s5_araddr, s6_araddr, s7_araddr;
  logic [2:0]  s0_arprot, s1_arprot, s2_arprot, s3_arprot, s4_arprot, s5_arprot, s6_arprot, s7_arprot;
  logic        s0_arvalid, s1_arvalid, s2_arvalid, s3_arvalid, s4_arvalid, s5_arvalid, s6_arvalid, s7_arvalid;
  logic        s0_arready, s1_arready, s2_arready, s3_arready, s4_arready, s5_arready, s6_arready, s7_arready;
  logic [31:0] s0_rdata, s1_rdata, s2_rdata, s3_rdata, s4_rdata, s5_rdata, s6_rdata, s7_rdata;
  logic [1:0]  s0_rresp, s1_rresp, s2_rresp, s3_rresp, s4_rresp, s5_rresp, s6_rresp, s7_rresp;
  logic        s0_rvalid, s1_rvalid, s2_rvalid, s3_rvalid, s4_rvalid, s5_rvalid, s6_rvalid, s7_rvalid;
  logic        s0_rready, s1_rready, s2_rready, s3_rready, s4_rready, s5_rready, s6_rready, s7_rready;

  //============================================================================
  // XMR Assignments
  //============================================================================
  
  // Clocks
  assign clk0 = tb_top.dut.clk0;
  assign clk1 = tb_top.dut.clk1;
  assign clk2 = tb_top.dut.clk2;
  assign clk3 = tb_top.dut.clk3;
  assign rst_n0 = tb_top.dut.rst_n0;
  assign rst_n1 = tb_top.dut.rst_n1;
  assign rst_n2 = tb_top.dut.rst_n2;
  assign rst_n3 = tb_top.dut.rst_n3;

  // Masters 0-7 (condensed)
  assign m0_awaddr = tb_top.dut.m0_awaddr; assign m0_awprot = tb_top.dut.m0_awprot; 
  assign m0_awvalid = tb_top.dut.m0_awvalid; assign m0_awready = tb_top.dut.m0_awready;
  assign m0_wdata = tb_top.dut.m0_wdata; assign m0_wstrb = tb_top.dut.m0_wstrb;
  assign m0_wvalid = tb_top.dut.m0_wvalid; assign m0_wready = tb_top.dut.m0_wready;
  assign m0_bresp = tb_top.dut.m0_bresp; assign m0_bvalid = tb_top.dut.m0_bvalid; assign m0_bready = tb_top.dut.m0_bready;
  assign m0_araddr = tb_top.dut.m0_araddr; assign m0_arprot = tb_top.dut.m0_arprot;
  assign m0_arvalid = tb_top.dut.m0_arvalid; assign m0_arready = tb_top.dut.m0_arready;
  assign m0_rdata = tb_top.dut.m0_rdata; assign m0_rresp = tb_top.dut.m0_rresp;
  assign m0_rvalid = tb_top.dut.m0_rvalid; assign m0_rready = tb_top.dut.m0_rready;

  assign m1_awaddr = tb_top.dut.m1_awaddr; assign m1_awprot = tb_top.dut.m1_awprot;
  assign m1_awvalid = tb_top.dut.m1_awvalid; assign m1_awready = tb_top.dut.m1_awready;
  assign m1_wdata = tb_top.dut.m1_wdata; assign m1_wstrb = tb_top.dut.m1_wstrb;
  assign m1_wvalid = tb_top.dut.m1_wvalid; assign m1_wready = tb_top.dut.m1_wready;
  assign m1_bresp = tb_top.dut.m1_bresp; assign m1_bvalid = tb_top.dut.m1_bvalid; assign m1_bready = tb_top.dut.m1_bready;
  assign m1_araddr = tb_top.dut.m1_araddr; assign m1_arprot = tb_top.dut.m1_arprot;
  assign m1_arvalid = tb_top.dut.m1_arvalid; assign m1_arready = tb_top.dut.m1_arready;
  assign m1_rdata = tb_top.dut.m1_rdata; assign m1_rresp = tb_top.dut.m1_rresp;
  assign m1_rvalid = tb_top.dut.m1_rvalid; assign m1_rready = tb_top.dut.m1_rready;

  assign m2_awaddr = tb_top.dut.m2_awaddr; assign m2_awprot = tb_top.dut.m2_awprot;
  assign m2_awvalid = tb_top.dut.m2_awvalid; assign m2_awready = tb_top.dut.m2_awready;
  assign m2_wdata = tb_top.dut.m2_wdata; assign m2_wstrb = tb_top.dut.m2_wstrb;
  assign m2_wvalid = tb_top.dut.m2_wvalid; assign m2_wready = tb_top.dut.m2_wready;
  assign m2_bresp = tb_top.dut.m2_bresp; assign m2_bvalid = tb_top.dut.m2_bvalid; assign m2_bready = tb_top.dut.m2_bready;
  assign m2_araddr = tb_top.dut.m2_araddr; assign m2_arprot = tb_top.dut.m2_arprot;
  assign m2_arvalid = tb_top.dut.m2_arvalid; assign m2_arready = tb_top.dut.m2_arready;
  assign m2_rdata = tb_top.dut.m2_rdata; assign m2_rresp = tb_top.dut.m2_rresp;
  assign m2_rvalid = tb_top.dut.m2_rvalid; assign m2_rready = tb_top.dut.m2_rready;

  assign m3_awaddr = tb_top.dut.m3_awaddr; assign m3_awprot = tb_top.dut.m3_awprot;
  assign m3_awvalid = tb_top.dut.m3_awvalid; assign m3_awready = tb_top.dut.m3_awready;
  assign m3_wdata = tb_top.dut.m3_wdata; assign m3_wstrb = tb_top.dut.m3_wstrb;
  assign m3_wvalid = tb_top.dut.m3_wvalid; assign m3_wready = tb_top.dut.m3_wready;
  assign m3_bresp = tb_top.dut.m3_bresp; assign m3_bvalid = tb_top.dut.m3_bvalid; assign m3_bready = tb_top.dut.m3_bready;
  assign m3_araddr = tb_top.dut.m3_araddr; assign m3_arprot = tb_top.dut.m3_arprot;
  assign m3_arvalid = tb_top.dut.m3_arvalid; assign m3_arready = tb_top.dut.m3_arready;
  assign m3_rdata = tb_top.dut.m3_rdata; assign m3_rresp = tb_top.dut.m3_rresp;
  assign m3_rvalid = tb_top.dut.m3_rvalid; assign m3_rready = tb_top.dut.m3_rready;

  assign m4_awaddr = tb_top.dut.m4_awaddr; assign m4_awprot = tb_top.dut.m4_awprot;
  assign m4_awvalid = tb_top.dut.m4_awvalid; assign m4_awready = tb_top.dut.m4_awready;
  assign m4_wdata = tb_top.dut.m4_wdata; assign m4_wstrb = tb_top.dut.m4_wstrb;
  assign m4_wvalid = tb_top.dut.m4_wvalid; assign m4_wready = tb_top.dut.m4_wready;
  assign m4_bresp = tb_top.dut.m4_bresp; assign m4_bvalid = tb_top.dut.m4_bvalid; assign m4_bready = tb_top.dut.m4_bready;
  assign m4_araddr = tb_top.dut.m4_araddr; assign m4_arprot = tb_top.dut.m4_arprot;
  assign m4_arvalid = tb_top.dut.m4_arvalid; assign m4_arready = tb_top.dut.m4_arready;
  assign m4_rdata = tb_top.dut.m4_rdata; assign m4_rresp = tb_top.dut.m4_rresp;
  assign m4_rvalid = tb_top.dut.m4_rvalid; assign m4_rready = tb_top.dut.m4_rready;

  assign m5_awaddr = tb_top.dut.m5_awaddr; assign m5_awprot = tb_top.dut.m5_awprot;
  assign m5_awvalid = tb_top.dut.m5_awvalid; assign m5_awready = tb_top.dut.m5_awready;
  assign m5_wdata = tb_top.dut.m5_wdata; assign m5_wstrb = tb_top.dut.m5_wstrb;
  assign m5_wvalid = tb_top.dut.m5_wvalid; assign m5_wready = tb_top.dut.m5_wready;
  assign m5_bresp = tb_top.dut.m5_bresp; assign m5_bvalid = tb_top.dut.m5_bvalid; assign m5_bready = tb_top.dut.m5_bready;
  assign m5_araddr = tb_top.dut.m5_araddr; assign m5_arprot = tb_top.dut.m5_arprot;
  assign m5_arvalid = tb_top.dut.m5_arvalid; assign m5_arready = tb_top.dut.m5_arready;
  assign m5_rdata = tb_top.dut.m5_rdata; assign m5_rresp = tb_top.dut.m5_rresp;
  assign m5_rvalid = tb_top.dut.m5_rvalid; assign m5_rready = tb_top.dut.m5_rready;

  assign m6_awaddr = tb_top.dut.m6_awaddr; assign m6_awprot = tb_top.dut.m6_awprot;
  assign m6_awvalid = tb_top.dut.m6_awvalid; assign m6_awready = tb_top.dut.m6_awready;
  assign m6_wdata = tb_top.dut.m6_wdata; assign m6_wstrb = tb_top.dut.m6_wstrb;
  assign m6_wvalid = tb_top.dut.m6_wvalid; assign m6_wready = tb_top.dut.m6_wready;
  assign m6_bresp = tb_top.dut.m6_bresp; assign m6_bvalid = tb_top.dut.m6_bvalid; assign m6_bready = tb_top.dut.m6_bready;
  assign m6_araddr = tb_top.dut.m6_araddr; assign m6_arprot = tb_top.dut.m6_arprot;
  assign m6_arvalid = tb_top.dut.m6_arvalid; assign m6_arready = tb_top.dut.m6_arready;
  assign m6_rdata = tb_top.dut.m6_rdata; assign m6_rresp = tb_top.dut.m6_rresp;
  assign m6_rvalid = tb_top.dut.m6_rvalid; assign m6_rready = tb_top.dut.m6_rready;

  assign m7_awaddr = tb_top.dut.m7_awaddr; assign m7_awprot = tb_top.dut.m7_awprot;
  assign m7_awvalid = tb_top.dut.m7_awvalid; assign m7_awready = tb_top.dut.m7_awready;
  assign m7_wdata = tb_top.dut.m7_wdata; assign m7_wstrb = tb_top.dut.m7_wstrb;
  assign m7_wvalid = tb_top.dut.m7_wvalid; assign m7_wready = tb_top.dut.m7_wready;
  assign m7_bresp = tb_top.dut.m7_bresp; assign m7_bvalid = tb_top.dut.m7_bvalid; assign m7_bready = tb_top.dut.m7_bready;
  assign m7_araddr = tb_top.dut.m7_araddr; assign m7_arprot = tb_top.dut.m7_arprot;
  assign m7_arvalid = tb_top.dut.m7_arvalid; assign m7_arready = tb_top.dut.m7_arready;
  assign m7_rdata = tb_top.dut.m7_rdata; assign m7_rresp = tb_top.dut.m7_rresp;
  assign m7_rvalid = tb_top.dut.m7_rvalid; assign m7_rready = tb_top.dut.m7_rready;

  // Slaves 0-7 (condensed)
  assign s0_awaddr = tb_top.dut.s0_awaddr; assign s0_awprot = tb_top.dut.s0_awprot;
  assign s0_awvalid = tb_top.dut.s0_awvalid; assign s0_awready = tb_top.dut.s0_awready;
  assign s0_wdata = tb_top.dut.s0_wdata; assign s0_wstrb = tb_top.dut.s0_wstrb;
  assign s0_wvalid = tb_top.dut.s0_wvalid; assign s0_wready = tb_top.dut.s0_wready;
  assign s0_bresp = tb_top.dut.s0_bresp; assign s0_bvalid = tb_top.dut.s0_bvalid; assign s0_bready = tb_top.dut.s0_bready;
  assign s0_araddr = tb_top.dut.s0_araddr; assign s0_arprot = tb_top.dut.s0_arprot;
  assign s0_arvalid = tb_top.dut.s0_arvalid; assign s0_arready = tb_top.dut.s0_arready;
  assign s0_rdata = tb_top.dut.s0_rdata; assign s0_rresp = tb_top.dut.s0_rresp;
  assign s0_rvalid = tb_top.dut.s0_rvalid; assign s0_rready = tb_top.dut.s0_rready;

  assign s1_awaddr = tb_top.dut.s1_awaddr; assign s1_awprot = tb_top.dut.s1_awprot;
  assign s1_awvalid = tb_top.dut.s1_awvalid; assign s1_awready = tb_top.dut.s1_awready;
  assign s1_wdata = tb_top.dut.s1_wdata; assign s1_wstrb = tb_top.dut.s1_wstrb;
  assign s1_wvalid = tb_top.dut.s1_wvalid; assign s1_wready = tb_top.dut.s1_wready;
  assign s1_bresp = tb_top.dut.s1_bresp; assign s1_bvalid = tb_top.dut.s1_bvalid; assign s1_bready = tb_top.dut.s1_bready;
  assign s1_araddr = tb_top.dut.s1_araddr; assign s1_arprot = tb_top.dut.s1_arprot;
  assign s1_arvalid = tb_top.dut.s1_arvalid; assign s1_arready = tb_top.dut.s1_arready;
  assign s1_rdata = tb_top.dut.s1_rdata; assign s1_rresp = tb_top.dut.s1_rresp;
  assign s1_rvalid = tb_top.dut.s1_rvalid; assign s1_rready = tb_top.dut.s1_rready;

  assign s2_awaddr = tb_top.dut.s2_awaddr; assign s2_awprot = tb_top.dut.s2_awprot;
  assign s2_awvalid = tb_top.dut.s2_awvalid; assign s2_awready = tb_top.dut.s2_awready;
  assign s2_wdata = tb_top.dut.s2_wdata; assign s2_wstrb = tb_top.dut.s2_wstrb;
  assign s2_wvalid = tb_top.dut.s2_wvalid; assign s2_wready = tb_top.dut.s2_wready;
  assign s2_bresp = tb_top.dut.s2_bresp; assign s2_bvalid = tb_top.dut.s2_bvalid; assign s2_bready = tb_top.dut.s2_bready;
  assign s2_araddr = tb_top.dut.s2_araddr; assign s2_arprot = tb_top.dut.s2_arprot;
  assign s2_arvalid = tb_top.dut.s2_arvalid; assign s2_arready = tb_top.dut.s2_arready;
  assign s2_rdata = tb_top.dut.s2_rdata; assign s2_rresp = tb_top.dut.s2_rresp;
  assign s2_rvalid = tb_top.dut.s2_rvalid; assign s2_rready = tb_top.dut.s2_rready;

  assign s3_awaddr = tb_top.dut.s3_awaddr; assign s3_awprot = tb_top.dut.s3_awprot;
  assign s3_awvalid = tb_top.dut.s3_awvalid; assign s3_awready = tb_top.dut.s3_awready;
  assign s3_wdata = tb_top.dut.s3_wdata; assign s3_wstrb = tb_top.dut.s3_wstrb;
  assign s3_wvalid = tb_top.dut.s3_wvalid; assign s3_wready = tb_top.dut.s3_wready;
  assign s3_bresp = tb_top.dut.s3_bresp; assign s3_bvalid = tb_top.dut.s3_bvalid; assign s3_bready = tb_top.dut.s3_bready;
  assign s3_araddr = tb_top.dut.s3_araddr; assign s3_arprot = tb_top.dut.s3_arprot;
  assign s3_arvalid = tb_top.dut.s3_arvalid; assign s3_arready = tb_top.dut.s3_arready;
  assign s3_rdata = tb_top.dut.s3_rdata; assign s3_rresp = tb_top.dut.s3_rresp;
  assign s3_rvalid = tb_top.dut.s3_rvalid; assign s3_rready = tb_top.dut.s3_rready;

  assign s4_awaddr = tb_top.dut.s4_awaddr; assign s4_awprot = tb_top.dut.s4_awprot;
  assign s4_awvalid = tb_top.dut.s4_awvalid; assign s4_awready = tb_top.dut.s4_awready;
  assign s4_wdata = tb_top.dut.s4_wdata; assign s4_wstrb = tb_top.dut.s4_wstrb;
  assign s4_wvalid = tb_top.dut.s4_wvalid; assign s4_wready = tb_top.dut.s4_wready;
  assign s4_bresp = tb_top.dut.s4_bresp; assign s4_bvalid = tb_top.dut.s4_bvalid; assign s4_bready = tb_top.dut.s4_bready;
  assign s4_araddr = tb_top.dut.s4_araddr; assign s4_arprot = tb_top.dut.s4_arprot;
  assign s4_arvalid = tb_top.dut.s4_arvalid; assign s4_arready = tb_top.dut.s4_arready;
  assign s4_rdata = tb_top.dut.s4_rdata; assign s4_rresp = tb_top.dut.s4_rresp;
  assign s4_rvalid = tb_top.dut.s4_rvalid; assign s4_rready = tb_top.dut.s4_rready;

  assign s5_awaddr = tb_top.dut.s5_awaddr; assign s5_awprot = tb_top.dut.s5_awprot;
  assign s5_awvalid = tb_top.dut.s5_awvalid; assign s5_awready = tb_top.dut.s5_awready;
  assign s5_wdata = tb_top.dut.s5_wdata; assign s5_wstrb = tb_top.dut.s5_wstrb;
  assign s5_wvalid = tb_top.dut.s5_wvalid; assign s5_wready = tb_top.dut.s5_wready;
  assign s5_bresp = tb_top.dut.s5_bresp; assign s5_bvalid = tb_top.dut.s5_bvalid; assign s5_bready = tb_top.dut.s5_bready;
  assign s5_araddr = tb_top.dut.s5_araddr; assign s5_arprot = tb_top.dut.s5_arprot;
  assign s5_arvalid = tb_top.dut.s5_arvalid; assign s5_arready = tb_top.dut.s5_arready;
  assign s5_rdata = tb_top.dut.s5_rdata; assign s5_rresp = tb_top.dut.s5_rresp;
  assign s5_rvalid = tb_top.dut.s5_rvalid; assign s5_rready = tb_top.dut.s5_rready;

  assign s6_awaddr = tb_top.dut.s6_awaddr; assign s6_awprot = tb_top.dut.s6_awprot;
  assign s6_awvalid = tb_top.dut.s6_awvalid; assign s6_awready = tb_top.dut.s6_awready;
  assign s6_wdata = tb_top.dut.s6_wdata; assign s6_wstrb = tb_top.dut.s6_wstrb;
  assign s6_wvalid = tb_top.dut.s6_wvalid; assign s6_wready = tb_top.dut.s6_wready;
  assign s6_bresp = tb_top.dut.s6_bresp; assign s6_bvalid = tb_top.dut.s6_bvalid; assign s6_bready = tb_top.dut.s6_bready;
  assign s6_araddr = tb_top.dut.s6_araddr; assign s6_arprot = tb_top.dut.s6_arprot;
  assign s6_arvalid = tb_top.dut.s6_arvalid; assign s6_arready = tb_top.dut.s6_arready;
  assign s6_rdata = tb_top.dut.s6_rdata; assign s6_rresp = tb_top.dut.s6_rresp;
  assign s6_rvalid = tb_top.dut.s6_rvalid; assign s6_rready = tb_top.dut.s6_rready;

  assign s7_awaddr = tb_top.dut.s7_awaddr; assign s7_awprot = tb_top.dut.s7_awprot;
  assign s7_awvalid = tb_top.dut.s7_awvalid; assign s7_awready = tb_top.dut.s7_awready;
  assign s7_wdata = tb_top.dut.s7_wdata; assign s7_wstrb = tb_top.dut.s7_wstrb;
  assign s7_wvalid = tb_top.dut.s7_wvalid; assign s7_wready = tb_top.dut.s7_wready;
  assign s7_bresp = tb_top.dut.s7_bresp; assign s7_bvalid = tb_top.dut.s7_bvalid; assign s7_bready = tb_top.dut.s7_bready;
  assign s7_araddr = tb_top.dut.s7_araddr; assign s7_arprot = tb_top.dut.s7_arprot;
  assign s7_arvalid = tb_top.dut.s7_arvalid; assign s7_arready = tb_top.dut.s7_arready;
  assign s7_rdata = tb_top.dut.s7_rdata; assign s7_rresp = tb_top.dut.s7_rresp;
  assign s7_rvalid = tb_top.dut.s7_rvalid; assign s7_rready = tb_top.dut.s7_rready;

`ifdef DASH_BOARD
  //============================================================================
  // DPI FUNCTION IMPORTS
  //============================================================================

  import "DPI-C" function void dash_init(input int timescale_unit, input int timescale_precision);
  import "DPI-C" function void dash_clock_edge(input int clock_id, input bit is_posedge, input longint raw_time);
  import "DPI-C" function void dash_update_time(input longint raw_time);
  import "DPI-C" function void dash_axi_write(input int agent_id, input bit is_master, input int address);
  import "DPI-C" function void dash_axi_read(input int agent_id, input bit is_master, input int address);
  import "DPI-C" function void dash_final_report();
  import "DPI-C" function void dash_start_display(input int enable);

  //============================================================================
  // INITIALIZATION
  //============================================================================
  // Send timescale information to C++ at start
  // Default timescale: timeunit=1ns, timeprecision=1ps
  // timescale_unit: -9 for 1ns, -12 for 1ps, -6 for 1us
  // Runtime control: +GRAPHICAL_DISPLAY=1 to enable graphical display
  
  initial begin
    int enable_display = 0;
    int found;
    dash_init(-9, -9);  // 1ns / 1ns (Verilator returns $time in timeunit, not precision)
    
    // Check for +GRAPHICAL_DISPLAY=1 runtime flag
    found = $value$plusargs("GRAPHICAL_DISPLAY=%d", enable_display);
    dash_start_display(enable_display);
  end

  //============================================================================
  // CLOCK EDGE MONITORING
  //============================================================================
  // Send first 100 edges for period calculation, then keep counting for performance

  int clk0_edges = 0;
  int clk1_edges = 0;
  int clk2_edges = 0;
  int clk3_edges = 0;

  // Clock 0
  always @(posedge clk0) begin
    // Always send posedges for counting
    dash_clock_edge(0, 1'b1, $time);
    // Count both edges for period calculation
    if (clk0_edges < 100) begin
      clk0_edges++;
    end
  end

  always @(negedge clk0) begin
    // Send negedges only during initial period calculation
    if (clk0_edges < 100) begin
      dash_clock_edge(0, 1'b0, $time);
      clk0_edges++;
    end
  end

  // Clock 1
  always @(posedge clk1) begin
    dash_clock_edge(1, 1'b1, $time);
    if (clk1_edges < 100) begin
      clk1_edges++;
    end
  end

  always @(negedge clk1) begin
    if (clk1_edges < 100) begin
      dash_clock_edge(1, 1'b0, $time);
      clk1_edges++;
    end
  end

  // Clock 2
  always @(posedge clk2) begin
    dash_clock_edge(2, 1'b1, $time);
    if (clk2_edges < 100) begin
      clk2_edges++;
    end
  end

  always @(negedge clk2) begin
    if (clk2_edges < 100) begin
      dash_clock_edge(2, 1'b0, $time);
      clk2_edges++;
    end
  end

  // Clock 3
  always @(posedge clk3) begin
    dash_clock_edge(3, 1'b1, $time);
    if (clk3_edges < 100) begin
      clk3_edges++;
    end
  end

  always @(negedge clk3) begin
    if (clk3_edges < 100) begin
      dash_clock_edge(3, 1'b0, $time);
      clk3_edges++;
    end
  end

  //============================================================================
  // TIME UPDATES
  //============================================================================
  // Send current time every 10 clk0 cycles

  int time_counter = 0;

  always @(posedge clk0) begin
    if (time_counter == 0) begin
      dash_update_time($time);
    end
    time_counter++;
    if (time_counter >= 10) begin
      time_counter = 0;
    end
  end

  //============================================================================
  // AXI TRANSACTION MONITORING
  //============================================================================

  // Masters 0-1 (clk0)
  always @(posedge clk0) begin
    if (m0_bvalid && m0_bready) dash_axi_write(0, 1'b1, m0_awaddr);
    if (m0_rvalid && m0_rready) dash_axi_read(0, 1'b1, m0_araddr);
    if (m1_bvalid && m1_bready) dash_axi_write(1, 1'b1, m1_awaddr);
    if (m1_rvalid && m1_rready) dash_axi_read(1, 1'b1, m1_araddr);
  end

  // Masters 2-3 (clk1)
  always @(posedge clk1) begin
    if (m2_bvalid && m2_bready) dash_axi_write(2, 1'b1, m2_awaddr);
    if (m2_rvalid && m2_rready) dash_axi_read(2, 1'b1, m2_araddr);
    if (m3_bvalid && m3_bready) dash_axi_write(3, 1'b1, m3_awaddr);
    if (m3_rvalid && m3_rready) dash_axi_read(3, 1'b1, m3_araddr);
  end

  // Masters 4-5 (clk2)
  always @(posedge clk2) begin
    if (m4_bvalid && m4_bready) dash_axi_write(4, 1'b1, m4_awaddr);
    if (m4_rvalid && m4_rready) dash_axi_read(4, 1'b1, m4_araddr);
    if (m5_bvalid && m5_bready) dash_axi_write(5, 1'b1, m5_awaddr);
    if (m5_rvalid && m5_rready) dash_axi_read(5, 1'b1, m5_araddr);
  end

  // Masters 6-7 (clk3)
  always @(posedge clk3) begin
    if (m6_bvalid && m6_bready) dash_axi_write(6, 1'b1, m6_awaddr);
    if (m6_rvalid && m6_rready) dash_axi_read(6, 1'b1, m6_araddr);
    if (m7_bvalid && m7_bready) dash_axi_write(7, 1'b1, m7_awaddr);
    if (m7_rvalid && m7_rready) dash_axi_read(7, 1'b1, m7_araddr);
  end

  // Slaves 0-1 (clk0)
  always @(posedge clk0) begin
    if (s0_bvalid && s0_bready) dash_axi_write(0, 1'b0, s0_awaddr);
    if (s0_rvalid && s0_rready) dash_axi_read(0, 1'b0, s0_araddr);
    if (s1_bvalid && s1_bready) dash_axi_write(1, 1'b0, s1_awaddr);
    if (s1_rvalid && s1_rready) dash_axi_read(1, 1'b0, s1_araddr);
  end

  // Slaves 2-3 (clk1)
  always @(posedge clk1) begin
    if (s2_bvalid && s2_bready) dash_axi_write(2, 1'b0, s2_awaddr);
    if (s2_rvalid && s2_rready) dash_axi_read(2, 1'b0, s2_araddr);
    if (s3_bvalid && s3_bready) dash_axi_write(3, 1'b0, s3_awaddr);
    if (s3_rvalid && s3_rready) dash_axi_read(3, 1'b0, s3_araddr);
  end

  // Slaves 4-5 (clk2)
  always @(posedge clk2) begin
    if (s4_bvalid && s4_bready) dash_axi_write(4, 1'b0, s4_awaddr);
    if (s4_rvalid && s4_rready) dash_axi_read(4, 1'b0, s4_araddr);
    if (s5_bvalid && s5_bready) dash_axi_write(5, 1'b0, s5_awaddr);
    if (s5_rvalid && s5_rready) dash_axi_read(5, 1'b0, s5_araddr);
  end

  // Slaves 6-7 (clk3)
  always @(posedge clk3) begin
    if (s6_bvalid && s6_bready) dash_axi_write(6, 1'b0, s6_awaddr);
    if (s6_rvalid && s6_rready) dash_axi_read(6, 1'b0, s6_araddr);
    if (s7_bvalid && s7_bready) dash_axi_write(7, 1'b0, s7_awaddr);
    if (s7_rvalid && s7_rready) dash_axi_read(7, 1'b0, s7_araddr);
  end

  //============================================================================
  // FINAL REPORT
  //============================================================================

  // Clock cycle counters for additional info
  int clk_count0 = 0;
  int clk_count1 = 0;
  int clk_count2 = 0;
  int clk_count3 = 0;

  always @(posedge clk0) clk_count0++;
  always @(posedge clk1) clk_count1++;
  always @(posedge clk2) clk_count2++;
  always @(posedge clk3) clk_count3++;

  final begin
    $display("========================================");
    $display("SIMULATION COMPLETE");
    $display("========================================");
    $display("FINAL SIM TIME: %0t", $time);
    $display("CLK COUNTS: clk0=%0d clk1=%0d clk2=%0d clk3=%0d", 
             clk_count0, clk_count1, clk_count2, clk_count3);
    $display("========================================");
    dash_final_report();
  end

`endif // DASH_BOARD

endmodule

`endif // DASHBOARD_HW_SV
