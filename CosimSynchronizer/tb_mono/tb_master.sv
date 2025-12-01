// tb_mono/tb_master.sv
// Monolithic master testbench
`timescale 1ns/1ns

module tb_master;

`ifdef DATA_WIDTH
    localparam int WIDTH = `DATA_WIDTH;
`else
    localparam int WIDTH = 1024;  // Default if not defined
`endif
    localparam int DATA_WIDTH = WIDTH;
    localparam int CLK_HIGH = 5;
    localparam int CLK_LOW  = 5;

    // Signals
    logic clk;
    logic [DATA_WIDTH-1:0] tx_data;
    logic [DATA_WIDTH-1:0] rx_data;
    logic [DATA_WIDTH-1:0] expected_data;

    int cycle_count;
    int pass_count, fail_count;
    int max_cycles = 5000000;
    logic display_enabled = 0; // Runtime display control

    //=========================================================================
    // ClockSource
    //=========================================================================
    ClockSource #(
        .PULSE_WIDTH_HIGH(CLK_HIGH),
        .PULSE_WIDTH_LOW(CLK_LOW),
        .INITIAL_STATE(0),
        .CLOCK_NAME("mono_clk")
    ) u_clk (
        .clk(clk)
    );

    //=========================================================================
    // DUT (Slave) instantiation
    //=========================================================================
    dut_slave #(
        .DATA_WIDTH(DATA_WIDTH)
    ) u_dut_slave (
        .clk(clk),
        .rx_data(tx_data),
        .tx_data(rx_data)
    );

    //=========================================================================
    // Test logic
    //=========================================================================
    initial begin
        if (!$value$plusargs("max_cycles=%d", max_cycles)) begin
            max_cycles = 2000000;
        end
        $value$plusargs("ENABLE_DISPLAY=%d", display_enabled);

        cycle_count = 0;
        pass_count = 0;
        fail_count = 0;
        tx_data = '0;
        expected_data = '0;

        $display("==============================================");
        $display("[MASTER_MONO] Starting - Clock HIGH=%0d LOW=%0d, max_cycles=%0d", CLK_HIGH, CLK_LOW, max_cycles);
        $display("==============================================");
    end

    // Generate new data on clock edge
    always @(posedge clk) begin
        cycle_count <= cycle_count + 1;

        // Check received data (slave returns previous cycle's data)
        if (cycle_count > 1) begin
            if (rx_data === expected_data) begin
                pass_count <= pass_count + 1;
                if (display_enabled) $display("[MASTER_MONO] @%0t Cycle %0d PASS", $time, cycle_count);
            end else begin
                fail_count <= fail_count + 1;
                $display("[MASTER_MONO] @%0t Cycle %0d FAIL", $time, cycle_count);
                if (DATA_WIDTH >= 64) begin
                    $display("  Expected: %h", expected_data[63:0]);
                    $display("  Got:      %h", rx_data[63:0]);
                end else begin
                    $display("  Expected: %h", expected_data);
                    $display("  Got:      %h", rx_data);
                end
            end
        end

        // Save for comparison next cycle
        expected_data <= tx_data;

        // Generate new random data
        for (int i = 0; i < DATA_WIDTH/32; i++) begin
            tx_data[i*32 +: 32] <= $urandom;
        end

        if (cycle_count >= max_cycles) begin
            $display("==============================================");
            $display("[MASTER_MONO] Done: PASS=%0d FAIL=%0d", pass_count, fail_count);
            $display("==============================================");
            $finish;
        end
    end

endmodule
