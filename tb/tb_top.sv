`ifndef TB_TOP_SV
`define TB_TOP_SV

`timescale 1ns/1ps

`include "uvm_macros.svh"
import uvm_pkg::*;
import axi_tb_pkg::*;

module tb_top;

  // Simple test factory function
  function uvm_component create_test(string test_name);
    case (test_name)
      "axi_simple_test":       return axi_simple_test::create_object("test", null);
      "axi_burst_test":        return axi_burst_test::create_object("test", null);
      "axi_random_test":       return axi_random_test::create_object("test", null);
      "axi_multi_vseq_test":   return axi_multi_vseq_test::create_object("test", null);
      "axi_interconnect_test": return axi_interconnect_test::create_object("test", null);
      "axi_stress_test":       return axi_stress_test::create_object("test", null);
      default: begin
        $display("Warning: Unknown test '%s', using axi_stress_test", test_name);
        return axi_stress_test::create_object("test", null);
      end
    endcase
  endfunction

  // ========================================================================
  // 4 INDEPENDENT CLOCKS FOR MULTI-CLOCK TESTING
  // ========================================================================
  logic clk0;  // 100 MHz
  logic clk1;  // 50 MHz
  logic clk2;  // 125 MHz
  logic clk3;  // 80 MHz

  logic rst_n0, rst_n1, rst_n2, rst_n3;

  // Plusarg parsing helpers (declared at module scope)
  string verbosity_str;
  int verbosity_val;

  
  `ifdef ALIGN_CLOCKS
  initial begin
    clk0 = 0;clk1 = 0;clk2 = 0;clk3 = 0;
    forever #5ns begin clk0 = ~clk0; clk1 = ~clk1; clk2 = ~clk2; clk3 = ~clk3; end// 100 MHz (10ns period)
  end
  `else
  // Clock generation - 4 different frequencies (no fractional periods)
  initial begin
    clk0 = 0;
    forever #5ns clk0 = ~clk0;  // 100 MHz (10ns period)
  end

  initial begin
    clk1 = 0;
    forever #10ns clk1 = ~clk1;  // 50 MHz (20ns period)
  end

  initial begin
    clk2 = 0;
    forever #4ns clk2 = ~clk2;  // 125 MHz (8ns period)
  end

  initial begin
    clk3 = 0;
    forever #6ns clk3 = ~clk3;  // 83.33 MHz (12ns period)
  end
  `endif

  // Reset generation
  initial begin
    rst_n0 = 0;
    rst_n1 = 0;
    rst_n2 = 0;
    rst_n3 = 0;
    #50ns;
    rst_n0 = 1;
    rst_n1 = 1;
    rst_n2 = 1;
    rst_n3 = 1;
  end

  // ========================================================================
  // AXI INTERFACES - 16 total (4 interconnects x 4 interfaces each)
  // Each set shares a common clock for that interconnect
  // ========================================================================

  // Interconnect 0 interfaces (clk0)
  axi_interface m0_axi_if(clk0, rst_n0);
  axi_interface m1_axi_if(clk0, rst_n0);
  axi_interface s0_axi_if(clk0, rst_n0);
  axi_interface s1_axi_if(clk0, rst_n0);

  // Interconnect 1 interfaces (clk1)
  axi_interface m2_axi_if(clk1, rst_n1);
  axi_interface m3_axi_if(clk1, rst_n1);
  axi_interface s2_axi_if(clk1, rst_n1);
  axi_interface s3_axi_if(clk1, rst_n1);

  // Interconnect 2 interfaces (clk2)
  axi_interface m4_axi_if(clk2, rst_n2);
  axi_interface m5_axi_if(clk2, rst_n2);
  axi_interface s4_axi_if(clk2, rst_n2);
  axi_interface s5_axi_if(clk2, rst_n2);

  // Interconnect 3 interfaces (clk3)
  axi_interface m6_axi_if(clk3, rst_n3);
  axi_interface m7_axi_if(clk3, rst_n3);
  axi_interface s6_axi_if(clk3, rst_n3);
  axi_interface s7_axi_if(clk3, rst_n3);

  // ========================================================================
  // DUT INSTANTIATION - AXI INTERCONNECT MESH (4 interconnects)
  // ========================================================================
  axi_interconnect_mesh dut (
    .clk0(clk0),
    .clk1(clk1),
    .clk2(clk2),
    .clk3(clk3),
    .rst_n0(rst_n0),
    .rst_n1(rst_n1),
    .rst_n2(rst_n2),
    .rst_n3(rst_n3),

    // Interconnect 0 (m0, m1, s0, s1)
    .m0_awaddr(m0_axi_if.m_awaddr), .m0_awprot(m0_axi_if.m_awprot), .m0_awvalid(m0_axi_if.m_awvalid), .m0_awready(m0_axi_if.m_awready),
    .m0_wdata(m0_axi_if.m_wdata), .m0_wstrb(m0_axi_if.m_wstrb), .m0_wvalid(m0_axi_if.m_wvalid), .m0_wready(m0_axi_if.m_wready),
    .m0_bresp(m0_axi_if.m_bresp), .m0_bvalid(m0_axi_if.m_bvalid), .m0_bready(m0_axi_if.m_bready),
    .m0_araddr(m0_axi_if.m_araddr), .m0_arprot(m0_axi_if.m_arprot), .m0_arvalid(m0_axi_if.m_arvalid), .m0_arready(m0_axi_if.m_arready),
    .m0_rdata(m0_axi_if.m_rdata), .m0_rresp(m0_axi_if.m_rresp), .m0_rvalid(m0_axi_if.m_rvalid), .m0_rready(m0_axi_if.m_rready),

    .m1_awaddr(m1_axi_if.m_awaddr), .m1_awprot(m1_axi_if.m_awprot), .m1_awvalid(m1_axi_if.m_awvalid), .m1_awready(m1_axi_if.m_awready),
    .m1_wdata(m1_axi_if.m_wdata), .m1_wstrb(m1_axi_if.m_wstrb), .m1_wvalid(m1_axi_if.m_wvalid), .m1_wready(m1_axi_if.m_wready),
    .m1_bresp(m1_axi_if.m_bresp), .m1_bvalid(m1_axi_if.m_bvalid), .m1_bready(m1_axi_if.m_bready),
    .m1_araddr(m1_axi_if.m_araddr), .m1_arprot(m1_axi_if.m_arprot), .m1_arvalid(m1_axi_if.m_arvalid), .m1_arready(m1_axi_if.m_arready),
    .m1_rdata(m1_axi_if.m_rdata), .m1_rresp(m1_axi_if.m_rresp), .m1_rvalid(m1_axi_if.m_rvalid), .m1_rready(m1_axi_if.m_rready),

    .s0_awaddr(s0_axi_if.s_awaddr), .s0_awprot(s0_axi_if.s_awprot), .s0_awvalid(s0_axi_if.s_awvalid), .s0_awready(s0_axi_if.s_awready),
    .s0_wdata(s0_axi_if.s_wdata), .s0_wstrb(s0_axi_if.s_wstrb), .s0_wvalid(s0_axi_if.s_wvalid), .s0_wready(s0_axi_if.s_wready),
    .s0_bresp(s0_axi_if.s_bresp), .s0_bvalid(s0_axi_if.s_bvalid), .s0_bready(s0_axi_if.s_bready),
    .s0_araddr(s0_axi_if.s_araddr), .s0_arprot(s0_axi_if.s_arprot), .s0_arvalid(s0_axi_if.s_arvalid), .s0_arready(s0_axi_if.s_arready),
    .s0_rdata(s0_axi_if.s_rdata), .s0_rresp(s0_axi_if.s_rresp), .s0_rvalid(s0_axi_if.s_rvalid), .s0_rready(s0_axi_if.s_rready),

    .s1_awaddr(s1_axi_if.s_awaddr), .s1_awprot(s1_axi_if.s_awprot), .s1_awvalid(s1_axi_if.s_awvalid), .s1_awready(s1_axi_if.s_awready),
    .s1_wdata(s1_axi_if.s_wdata), .s1_wstrb(s1_axi_if.s_wstrb), .s1_wvalid(s1_axi_if.s_wvalid), .s1_wready(s1_axi_if.s_wready),
    .s1_bresp(s1_axi_if.s_bresp), .s1_bvalid(s1_axi_if.s_bvalid), .s1_bready(s1_axi_if.s_bready),
    .s1_araddr(s1_axi_if.s_araddr), .s1_arprot(s1_axi_if.s_arprot), .s1_arvalid(s1_axi_if.s_arvalid), .s1_arready(s1_axi_if.s_arready),
    .s1_rdata(s1_axi_if.s_rdata), .s1_rresp(s1_axi_if.s_rresp), .s1_rvalid(s1_axi_if.s_rvalid), .s1_rready(s1_axi_if.s_rready),

    // Interconnect 1 (m2, m3, s2, s3)
    .m2_awaddr(m2_axi_if.m_awaddr), .m2_awprot(m2_axi_if.m_awprot), .m2_awvalid(m2_axi_if.m_awvalid), .m2_awready(m2_axi_if.m_awready),
    .m2_wdata(m2_axi_if.m_wdata), .m2_wstrb(m2_axi_if.m_wstrb), .m2_wvalid(m2_axi_if.m_wvalid), .m2_wready(m2_axi_if.m_wready),
    .m2_bresp(m2_axi_if.m_bresp), .m2_bvalid(m2_axi_if.m_bvalid), .m2_bready(m2_axi_if.m_bready),
    .m2_araddr(m2_axi_if.m_araddr), .m2_arprot(m2_axi_if.m_arprot), .m2_arvalid(m2_axi_if.m_arvalid), .m2_arready(m2_axi_if.m_arready),
    .m2_rdata(m2_axi_if.m_rdata), .m2_rresp(m2_axi_if.m_rresp), .m2_rvalid(m2_axi_if.m_rvalid), .m2_rready(m2_axi_if.m_rready),

    .m3_awaddr(m3_axi_if.m_awaddr), .m3_awprot(m3_axi_if.m_awprot), .m3_awvalid(m3_axi_if.m_awvalid), .m3_awready(m3_axi_if.m_awready),
    .m3_wdata(m3_axi_if.m_wdata), .m3_wstrb(m3_axi_if.m_wstrb), .m3_wvalid(m3_axi_if.m_wvalid), .m3_wready(m3_axi_if.m_wready),
    .m3_bresp(m3_axi_if.m_bresp), .m3_bvalid(m3_axi_if.m_bvalid), .m3_bready(m3_axi_if.m_bready),
    .m3_araddr(m3_axi_if.m_araddr), .m3_arprot(m3_axi_if.m_arprot), .m3_arvalid(m3_axi_if.m_arvalid), .m3_arready(m3_axi_if.m_arready),
    .m3_rdata(m3_axi_if.m_rdata), .m3_rresp(m3_axi_if.m_rresp), .m3_rvalid(m3_axi_if.m_rvalid), .m3_rready(m3_axi_if.m_rready),

    .s2_awaddr(s2_axi_if.s_awaddr), .s2_awprot(s2_axi_if.s_awprot), .s2_awvalid(s2_axi_if.s_awvalid), .s2_awready(s2_axi_if.s_awready),
    .s2_wdata(s2_axi_if.s_wdata), .s2_wstrb(s2_axi_if.s_wstrb), .s2_wvalid(s2_axi_if.s_wvalid), .s2_wready(s2_axi_if.s_wready),
    .s2_bresp(s2_axi_if.s_bresp), .s2_bvalid(s2_axi_if.s_bvalid), .s2_bready(s2_axi_if.s_bready),
    .s2_araddr(s2_axi_if.s_araddr), .s2_arprot(s2_axi_if.s_arprot), .s2_arvalid(s2_axi_if.s_arvalid), .s2_arready(s2_axi_if.s_arready),
    .s2_rdata(s2_axi_if.s_rdata), .s2_rresp(s2_axi_if.s_rresp), .s2_rvalid(s2_axi_if.s_rvalid), .s2_rready(s2_axi_if.s_rready),

    .s3_awaddr(s3_axi_if.s_awaddr), .s3_awprot(s3_axi_if.s_awprot), .s3_awvalid(s3_axi_if.s_awvalid), .s3_awready(s3_axi_if.s_awready),
    .s3_wdata(s3_axi_if.s_wdata), .s3_wstrb(s3_axi_if.s_wstrb), .s3_wvalid(s3_axi_if.s_wvalid), .s3_wready(s3_axi_if.s_wready),
    .s3_bresp(s3_axi_if.s_bresp), .s3_bvalid(s3_axi_if.s_bvalid), .s3_bready(s3_axi_if.s_bready),
    .s3_araddr(s3_axi_if.s_araddr), .s3_arprot(s3_axi_if.s_arprot), .s3_arvalid(s3_axi_if.s_arvalid), .s3_arready(s3_axi_if.s_arready),
    .s3_rdata(s3_axi_if.s_rdata), .s3_rresp(s3_axi_if.s_rresp), .s3_rvalid(s3_axi_if.s_rvalid), .s3_rready(s3_axi_if.s_rready),

    // Interconnect 2 (m4, m5, s4, s5)
    .m4_awaddr(m4_axi_if.m_awaddr), .m4_awprot(m4_axi_if.m_awprot), .m4_awvalid(m4_axi_if.m_awvalid), .m4_awready(m4_axi_if.m_awready),
    .m4_wdata(m4_axi_if.m_wdata), .m4_wstrb(m4_axi_if.m_wstrb), .m4_wvalid(m4_axi_if.m_wvalid), .m4_wready(m4_axi_if.m_wready),
    .m4_bresp(m4_axi_if.m_bresp), .m4_bvalid(m4_axi_if.m_bvalid), .m4_bready(m4_axi_if.m_bready),
    .m4_araddr(m4_axi_if.m_araddr), .m4_arprot(m4_axi_if.m_arprot), .m4_arvalid(m4_axi_if.m_arvalid), .m4_arready(m4_axi_if.m_arready),
    .m4_rdata(m4_axi_if.m_rdata), .m4_rresp(m4_axi_if.m_rresp), .m4_rvalid(m4_axi_if.m_rvalid), .m4_rready(m4_axi_if.m_rready),

    .m5_awaddr(m5_axi_if.m_awaddr), .m5_awprot(m5_axi_if.m_awprot), .m5_awvalid(m5_axi_if.m_awvalid), .m5_awready(m5_axi_if.m_awready),
    .m5_wdata(m5_axi_if.m_wdata), .m5_wstrb(m5_axi_if.m_wstrb), .m5_wvalid(m5_axi_if.m_wvalid), .m5_wready(m5_axi_if.m_wready),
    .m5_bresp(m5_axi_if.m_bresp), .m5_bvalid(m5_axi_if.m_bvalid), .m5_bready(m5_axi_if.m_bready),
    .m5_araddr(m5_axi_if.m_araddr), .m5_arprot(m5_axi_if.m_arprot), .m5_arvalid(m5_axi_if.m_arvalid), .m5_arready(m5_axi_if.m_arready),
    .m5_rdata(m5_axi_if.m_rdata), .m5_rresp(m5_axi_if.m_rresp), .m5_rvalid(m5_axi_if.m_rvalid), .m5_rready(m5_axi_if.m_rready),

    .s4_awaddr(s4_axi_if.s_awaddr), .s4_awprot(s4_axi_if.s_awprot), .s4_awvalid(s4_axi_if.s_awvalid), .s4_awready(s4_axi_if.s_awready),
    .s4_wdata(s4_axi_if.s_wdata), .s4_wstrb(s4_axi_if.s_wstrb), .s4_wvalid(s4_axi_if.s_wvalid), .s4_wready(s4_axi_if.s_wready),
    .s4_bresp(s4_axi_if.s_bresp), .s4_bvalid(s4_axi_if.s_bvalid), .s4_bready(s4_axi_if.s_bready),
    .s4_araddr(s4_axi_if.s_araddr), .s4_arprot(s4_axi_if.s_arprot), .s4_arvalid(s4_axi_if.s_arvalid), .s4_arready(s4_axi_if.s_arready),
    .s4_rdata(s4_axi_if.s_rdata), .s4_rresp(s4_axi_if.s_rresp), .s4_rvalid(s4_axi_if.s_rvalid), .s4_rready(s4_axi_if.s_rready),

    .s5_awaddr(s5_axi_if.s_awaddr), .s5_awprot(s5_axi_if.s_awprot), .s5_awvalid(s5_axi_if.s_awvalid), .s5_awready(s5_axi_if.s_awready),
    .s5_wdata(s5_axi_if.s_wdata), .s5_wstrb(s5_axi_if.s_wstrb), .s5_wvalid(s5_axi_if.s_wvalid), .s5_wready(s5_axi_if.s_wready),
    .s5_bresp(s5_axi_if.s_bresp), .s5_bvalid(s5_axi_if.s_bvalid), .s5_bready(s5_axi_if.s_bready),
    .s5_araddr(s5_axi_if.s_araddr), .s5_arprot(s5_axi_if.s_arprot), .s5_arvalid(s5_axi_if.s_arvalid), .s5_arready(s5_axi_if.s_arready),
    .s5_rdata(s5_axi_if.s_rdata), .s5_rresp(s5_axi_if.s_rresp), .s5_rvalid(s5_axi_if.s_rvalid), .s5_rready(s5_axi_if.s_rready),

    // Interconnect 3 (m6, m7, s6, s7)
    .m6_awaddr(m6_axi_if.m_awaddr), .m6_awprot(m6_axi_if.m_awprot), .m6_awvalid(m6_axi_if.m_awvalid), .m6_awready(m6_axi_if.m_awready),
    .m6_wdata(m6_axi_if.m_wdata), .m6_wstrb(m6_axi_if.m_wstrb), .m6_wvalid(m6_axi_if.m_wvalid), .m6_wready(m6_axi_if.m_wready),
    .m6_bresp(m6_axi_if.m_bresp), .m6_bvalid(m6_axi_if.m_bvalid), .m6_bready(m6_axi_if.m_bready),
    .m6_araddr(m6_axi_if.m_araddr), .m6_arprot(m6_axi_if.m_arprot), .m6_arvalid(m6_axi_if.m_arvalid), .m6_arready(m6_axi_if.m_arready),
    .m6_rdata(m6_axi_if.m_rdata), .m6_rresp(m6_axi_if.m_rresp), .m6_rvalid(m6_axi_if.m_rvalid), .m6_rready(m6_axi_if.m_rready),

    .m7_awaddr(m7_axi_if.m_awaddr), .m7_awprot(m7_axi_if.m_awprot), .m7_awvalid(m7_axi_if.m_awvalid), .m7_awready(m7_axi_if.m_awready),
    .m7_wdata(m7_axi_if.m_wdata), .m7_wstrb(m7_axi_if.m_wstrb), .m7_wvalid(m7_axi_if.m_wvalid), .m7_wready(m7_axi_if.m_wready),
    .m7_bresp(m7_axi_if.m_bresp), .m7_bvalid(m7_axi_if.m_bvalid), .m7_bready(m7_axi_if.m_bready),
    .m7_araddr(m7_axi_if.m_araddr), .m7_arprot(m7_axi_if.m_arprot), .m7_arvalid(m7_axi_if.m_arvalid), .m7_arready(m7_axi_if.m_arready),
    .m7_rdata(m7_axi_if.m_rdata), .m7_rresp(m7_axi_if.m_rresp), .m7_rvalid(m7_axi_if.m_rvalid), .m7_rready(m7_axi_if.m_rready),

    .s6_awaddr(s6_axi_if.s_awaddr), .s6_awprot(s6_axi_if.s_awprot), .s6_awvalid(s6_axi_if.s_awvalid), .s6_awready(s6_axi_if.s_awready),
    .s6_wdata(s6_axi_if.s_wdata), .s6_wstrb(s6_axi_if.s_wstrb), .s6_wvalid(s6_axi_if.s_wvalid), .s6_wready(s6_axi_if.s_wready),
    .s6_bresp(s6_axi_if.s_bresp), .s6_bvalid(s6_axi_if.s_bvalid), .s6_bready(s6_axi_if.s_bready),
    .s6_araddr(s6_axi_if.s_araddr), .s6_arprot(s6_axi_if.s_arprot), .s6_arvalid(s6_axi_if.s_arvalid), .s6_arready(s6_axi_if.s_arready),
    .s6_rdata(s6_axi_if.s_rdata), .s6_rresp(s6_axi_if.s_rresp), .s6_rvalid(s6_axi_if.s_rvalid), .s6_rready(s6_axi_if.s_rready),

    .s7_awaddr(s7_axi_if.s_awaddr), .s7_awprot(s7_axi_if.s_awprot), .s7_awvalid(s7_axi_if.s_awvalid), .s7_awready(s7_axi_if.s_awready),
    .s7_wdata(s7_axi_if.s_wdata), .s7_wstrb(s7_axi_if.s_wstrb), .s7_wvalid(s7_axi_if.s_wvalid), .s7_wready(s7_axi_if.s_wready),
    .s7_bresp(s7_axi_if.s_bresp), .s7_bvalid(s7_axi_if.s_bvalid), .s7_bready(s7_axi_if.s_bready),
    .s7_araddr(s7_axi_if.s_araddr), .s7_arprot(s7_axi_if.s_arprot), .s7_arvalid(s7_axi_if.s_arvalid), .s7_arready(s7_axi_if.s_arready),
    .s7_rdata(s7_axi_if.s_rdata), .s7_rresp(s7_axi_if.s_rresp), .s7_rvalid(s7_axi_if.s_rvalid), .s7_rready(s7_axi_if.s_rready)
  );

  // UVM configuration and test start
  initial begin
    string test_name;
    uvm_component test_inst;
    uvm_phase phase;

    // Store all 16 interfaces in config db (4 interconnects x 4 interfaces each)
    // Using simplified paths that work with our minimal UVM implementation

    // Interconnect 0
    uvm_config_db#(virtual axi_interface)::set(null, "env.master_agent[0]", "vif", m0_axi_if);
    uvm_config_db#(virtual axi_interface)::set(null, "env.master_agent[1]", "vif", m1_axi_if);
    uvm_config_db#(virtual axi_interface)::set(null, "env.slave_agent[0]", "vif", s0_axi_if);
    uvm_config_db#(virtual axi_interface)::set(null, "env.slave_agent[1]", "vif", s1_axi_if);

    // Interconnect 1
    uvm_config_db#(virtual axi_interface)::set(null, "env.master_agent[2]", "vif", m2_axi_if);
    uvm_config_db#(virtual axi_interface)::set(null, "env.master_agent[3]", "vif", m3_axi_if);
    uvm_config_db#(virtual axi_interface)::set(null, "env.slave_agent[2]", "vif", s2_axi_if);
    uvm_config_db#(virtual axi_interface)::set(null, "env.slave_agent[3]", "vif", s3_axi_if);

    // Interconnect 2
    uvm_config_db#(virtual axi_interface)::set(null, "env.master_agent[4]", "vif", m4_axi_if);
    uvm_config_db#(virtual axi_interface)::set(null, "env.master_agent[5]", "vif", m5_axi_if);
    uvm_config_db#(virtual axi_interface)::set(null, "env.slave_agent[4]", "vif", s4_axi_if);
    uvm_config_db#(virtual axi_interface)::set(null, "env.slave_agent[5]", "vif", s5_axi_if);

    // Interconnect 3
    uvm_config_db#(virtual axi_interface)::set(null, "env.master_agent[6]", "vif", m6_axi_if);
    uvm_config_db#(virtual axi_interface)::set(null, "env.master_agent[7]", "vif", m7_axi_if);
    uvm_config_db#(virtual axi_interface)::set(null, "env.slave_agent[6]", "vif", s6_axi_if);
    uvm_config_db#(virtual axi_interface)::set(null, "env.slave_agent[7]", "vif", s7_axi_if);

    // Also set with wildcard for broader matching
    uvm_config_db#(virtual axi_interface)::set(null, "*.master_agent[0]*", "vif", m0_axi_if);
    uvm_config_db#(virtual axi_interface)::set(null, "*.master_agent[1]*", "vif", m1_axi_if);
    uvm_config_db#(virtual axi_interface)::set(null, "*.slave_agent[0]*", "vif", s0_axi_if);
    uvm_config_db#(virtual axi_interface)::set(null, "*.slave_agent[1]*", "vif", s1_axi_if);
    uvm_config_db#(virtual axi_interface)::set(null, "*.master_agent[2]*", "vif", m2_axi_if);
    uvm_config_db#(virtual axi_interface)::set(null, "*.master_agent[3]*", "vif", m3_axi_if);
    uvm_config_db#(virtual axi_interface)::set(null, "*.slave_agent[2]*", "vif", s2_axi_if);
    uvm_config_db#(virtual axi_interface)::set(null, "*.slave_agent[3]*", "vif", s3_axi_if);
    uvm_config_db#(virtual axi_interface)::set(null, "*.master_agent[4]*", "vif", m4_axi_if);
    uvm_config_db#(virtual axi_interface)::set(null, "*.master_agent[5]*", "vif", m5_axi_if);
    uvm_config_db#(virtual axi_interface)::set(null, "*.slave_agent[4]*", "vif", s4_axi_if);
    uvm_config_db#(virtual axi_interface)::set(null, "*.slave_agent[5]*", "vif", s5_axi_if);
    uvm_config_db#(virtual axi_interface)::set(null, "*.master_agent[6]*", "vif", m6_axi_if);
    uvm_config_db#(virtual axi_interface)::set(null, "*.master_agent[7]*", "vif", m7_axi_if);
    uvm_config_db#(virtual axi_interface)::set(null, "*.slave_agent[6]*", "vif", s6_axi_if);
    uvm_config_db#(virtual axi_interface)::set(null, "*.slave_agent[7]*", "vif", s7_axi_if);

    // Conditional waveform dumping (only if VCD=1 plusarg is provided)
    if ($test$plusargs("VCD")) begin
      $dumpfile("axi_interconnect_mesh.vcd");
      $dumpvars(0, tb_top);
      $display("VCD dumping enabled: axi_interconnect_mesh.vcd");
    end

    // Get test name from plusarg, default to axi_stress_test
    if (!$value$plusargs("TEST=%s", test_name)) begin
      test_name = "axi_stress_test";
    end

    // Parse UVM verbosity via UVM_DEBUG (integer) or UVM_VERBOSITY (string)
    if ($value$plusargs("UVM_DEBUG=%d", verbosity_val)) begin
      uvm_pkg::global_verbosity = uvm_pkg::uvm_verbosity'(verbosity_val);
      $display("Set UVM verbosity from UVM_DEBUG to %0d (%s)", verbosity_val,
               verbosity_val == 0 ? "UVM_NONE" :
               verbosity_val == 100 ? "UVM_LOW" :
               verbosity_val == 200 ? "UVM_MEDIUM" :
               verbosity_val == 300 ? "UVM_HIGH" :
               verbosity_val == 400 ? "UVM_FULL" :
               verbosity_val == 500 ? "UVM_DEBUG" : "UNKNOWN");
    end else if ($value$plusargs("UVM_VERBOSITY=%s", verbosity_str)) begin
      // Normalize token to uppercase and remove optional UVM_ prefix
      string tok = verbosity_str;
      // remove prefix if present  
      if (tok.len() >= 4 && tok.substr(0,3) == "UVM_") begin
        tok = tok.substr(4, tok.len()-1);
      end
      // try parse as number
      if ($sscanf(tok, "%d", verbosity_val) == 1) begin
        uvm_pkg::global_verbosity = uvm_pkg::uvm_verbosity'(verbosity_val);
      end else begin
        if (tok == "NONE") uvm_pkg::global_verbosity = uvm_pkg::UVM_NONE;
        else if (tok == "LOW") uvm_pkg::global_verbosity = uvm_pkg::UVM_LOW;
        else if (tok == "MEDIUM" || tok == "MEDIAM") uvm_pkg::global_verbosity = uvm_pkg::UVM_MEDIUM;
        else if (tok == "HIGH") uvm_pkg::global_verbosity = uvm_pkg::UVM_HIGH;
        else if (tok == "FULL") uvm_pkg::global_verbosity = uvm_pkg::UVM_FULL;
        else if (tok == "DEBUG") uvm_pkg::global_verbosity = uvm_pkg::UVM_DEBUG;
        else begin
          $display("WARNING: Unknown UVM verbosity '%s' (tok='%s'), defaulting to UVM_MEDIUM", verbosity_str, tok);
          uvm_pkg::global_verbosity = uvm_pkg::UVM_MEDIUM;
        end
      end
      $display("Set UVM verbosity to %0d (%s)", uvm_pkg::global_verbosity,
               uvm_pkg::global_verbosity == uvm_pkg::UVM_NONE ? "UVM_NONE" :
               uvm_pkg::global_verbosity == uvm_pkg::UVM_LOW ? "UVM_LOW" :
               uvm_pkg::global_verbosity == uvm_pkg::UVM_MEDIUM ? "UVM_MEDIUM" :
               uvm_pkg::global_verbosity == uvm_pkg::UVM_HIGH ? "UVM_HIGH" :
               uvm_pkg::global_verbosity == uvm_pkg::UVM_FULL ? "UVM_FULL" :
               uvm_pkg::global_verbosity == uvm_pkg::UVM_DEBUG ? "UVM_DEBUG" : "UNKNOWN");
    end else begin
      $display("UVM verbosity: %0d (default, use +UVM_DEBUG=<0-5> or +UVM_VERBOSITY=<level>)", uvm_pkg::global_verbosity);
    end

    $display("========================================");
    $display("UVM Testbench - 4-Clock Mesh Configuration");
    $display("4x (2 Master x 2 Slave) AXI Interconnects");
    $display("Test: %s", test_name);
    $display("========================================");
    $display("Clock Frequencies:");
    $display("  clk0: 100.00 MHz (10 ns period)");
    $display("  clk1:  50.00 MHz (20 ns period)");
    $display("  clk2: 125.00 MHz ( 8 ns period)");
    $display("  clk3:  83.33 MHz (12 ns period)");
    $display("========================================");
    $display("Address Map (per interconnect):");
    $display("  Slave 0: 0x0000_0000 - 0x0FFF_FFFF");
    $display("  Slave 1: 0x1000_0000 - 0x1FFF_FFFF");
    $display("========================================");

    // Create the selected test
    test_inst = create_test(test_name);

    // Create phase and run
    phase = new("uvm_phase");
    run_phases(test_inst, phase);

    $display("========================================");
    $display("Test Complete");
    $display("========================================");
  end

  // Timeout watchdog
  initial begin
    #10ms;
    `uvm_fatal("TIMEOUT", "Test timeout!")
  end

endmodule

`endif
