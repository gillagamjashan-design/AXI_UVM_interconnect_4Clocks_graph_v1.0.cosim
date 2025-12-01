// ClockSource/ClockSource.sv
// Clock generation library - generates clocks and registers them with C++ predictor
`timescale 1ns/1ps

module ClockSource #(
    parameter int    PULSE_WIDTH_HIGH = 5,
    parameter int    PULSE_WIDTH_LOW  = 5,
    parameter bit    INITIAL_STATE    = 0,
    parameter string CLOCK_NAME       = "CLK"
) (
    output logic clk
);

    // DPI import to register clock with C++ predictor
    import "DPI-C" function void clock_register(
        input string name,
        input int    high_time,
        input int    low_time,
        input bit    start_val
    );

    initial begin
        clk = INITIAL_STATE;
        clock_register(CLOCK_NAME, PULSE_WIDTH_HIGH, PULSE_WIDTH_LOW, INITIAL_STATE);

        if (INITIAL_STATE == 1) begin
            forever begin
                #(PULSE_WIDTH_HIGH) clk = ~clk;
                #(PULSE_WIDTH_LOW)  clk = ~clk;
            end
        end else begin
            forever begin
                #(PULSE_WIDTH_LOW)  clk = ~clk;
                #(PULSE_WIDTH_HIGH) clk = ~clk;
            end
        end
    end

endmodule
