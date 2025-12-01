// tb_mono/dut_slave.sv
// Monolithic slave module
`timescale 1ns/1ns

module dut_slave #(
    parameter int DATA_WIDTH = 1024
) (
    input  logic clk,
    input  logic [DATA_WIDTH-1:0] rx_data,
    output logic [DATA_WIDTH-1:0] tx_data
);

    int cycle_count;
    logic display_enabled = 0; // Runtime display control

    initial begin
        $value$plusargs("ENABLE_DISPLAY=%d", display_enabled);
        cycle_count = 0;
        tx_data = '0;
    end

    always @(posedge clk) begin
        cycle_count <= cycle_count + 1;

        if (display_enabled) begin
            if (DATA_WIDTH >= 64)
                $display("[SLAVE_MONO] @%0t Cycle %0d RX=%h", $time, cycle_count, rx_data[63:0]);
            else
                $display("[SLAVE_MONO] @%0t Cycle %0d RX=%h", $time, cycle_count, rx_data);
        end

        // Store current for next cycle output (1 cycle delay)
        tx_data <= rx_data;
    end

endmodule
