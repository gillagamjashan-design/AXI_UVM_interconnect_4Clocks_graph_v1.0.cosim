// ==============================================================================
// SyncEventGenerator.sv - Synchronization Event Generator
// ==============================================================================
`timescale 1ns/1ns

module SyncEventGenerator (
    output logic sync_event
);

    // Configuration
    localparam SYNC_MODE = 0;  // 0=ALL_EDGES, 1=POSEDGE_ALL, 2=NEGEDGE_ALL, 3=POSEDGE_CLK0, 4=POSEDGE_CLK1, 5=POSEDGE_CLK2, 6=POSEDGE_CLK3
    
    // XMR to get clocks from tb_top
    wire clk0 = tb_top.clk0;
    wire clk1 = tb_top.clk1;
    wire clk2 = tb_top.clk2;
    wire clk3 = tb_top.clk3;
    
    initial sync_event = 0;
    
    generate
        if (SYNC_MODE == 0) begin : ALL_EDGES
            always @(clk0 or clk1 or clk2 or clk3) begin
                sync_event = ~sync_event;
            end
        end
        else if (SYNC_MODE == 1) begin : POSEDGE_ALL
            always @(posedge clk0 or posedge clk1 or posedge clk2 or posedge clk3) begin
                sync_event = ~sync_event;
            end
        end
        else if (SYNC_MODE == 2) begin : NEGEDGE_ALL
            always @(negedge clk0 or negedge clk1 or negedge clk2 or negedge clk3) begin
                sync_event = ~sync_event;
            end
        end
        else if (SYNC_MODE == 3) begin : POSEDGE_CLK0
            always @(posedge clk0) begin
                sync_event = ~sync_event;
            end
        end
        else if (SYNC_MODE == 4) begin : POSEDGE_CLK1
            always @(posedge clk1) begin
                sync_event = ~sync_event;
            end
        end
        else if (SYNC_MODE == 5) begin : POSEDGE_CLK2
            always @(posedge clk2) begin
                sync_event = ~sync_event;
            end
        end
        else if (SYNC_MODE == 6) begin : POSEDGE_CLK3
            always @(posedge clk3) begin
                sync_event = ~sync_event;
            end
        end
    endgenerate

endmodule
