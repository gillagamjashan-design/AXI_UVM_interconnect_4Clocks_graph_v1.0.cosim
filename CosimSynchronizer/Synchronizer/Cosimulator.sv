// ==============================================================================
// Cosimulator.sv - Co-Simulation Controller Module
// ==============================================================================
// Description:
//   Synchronization controller that coordinates timing between multiple
//   simulation instances. Generates sync pulses based on C++ clock predictor
//   and manages barrier synchronization.
//
// Parameters:
//   INSTANCE_ID  - Unique identifier for this instance (0 or 1)
//   SESSION_NAME - Shared session name for IPC communication
//
// Ports:
//   sync_data    - Output pulse for triggering data exchange
//   sync_done    - Input acknowledgment from DataIO module
//   sync_trigger - Input custom synchronization trigger (optional, for future use)
//
// Operation:
//   1. Calls cosim_sync() to coordinate with other instance
//   2. Advances simulation time to next clock edge
//   3. Toggles sync_data to trigger DataIO operations
//   4. Waits for sync_done acknowledgment
// ==============================================================================
`timescale 1ns/1ns

module Cosimulator #(
    parameter int    INSTANCE_ID  = 0,
    parameter string SESSION_NAME = "cosim"
) (
    output logic sync_data,
    input logic  sync_done,
    input logic  sync_trigger = 0  // Future: user-defined sync event
);

    // DPI imports
    import "DPI-C" function int  cosim_init(input int instance_id, input string session, input string sync_mode);
    import "DPI-C" function void cosim_cleanup();
    import "DPI-C" function longint cosim_sync(input longint current_time);

    string sync_mode = "LOCKSTEP";
    logic display_enabled = 0;

    // Setup in initial block
    initial begin
        int result;
        longint next_time;

        // Parse plusargs
        $value$plusargs("SYNC_MODE=%s", sync_mode);
        $value$plusargs("ENABLE_DISPLAY=%d", display_enabled);

        // Initialize pulse
        sync_data = 0;

        // Display config
        if (display_enabled) begin
            $display("[Cosim] SYNC_MODE=%s", sync_mode);
        end

        // Initialize C++ side
        result = cosim_init(INSTANCE_ID, SESSION_NAME, sync_mode);
        if (result != 0) begin
            $display("[Cosim] ERROR: Init failed (%0d)", result);
            $finish;
        end

        if (display_enabled) begin
            $display("[Cosim] Instance %0d ready", INSTANCE_ID);
        end

        // Main loop: toggle pulse, sync, advance time
        forever begin

            // Sync and get next time from C++ predictor
            next_time = cosim_sync($time);

            // Check for done
            if (next_time == -1) begin
                if (display_enabled) $display("[%0t] Cosim: Done", $time);
                $finish;
            end

            // Advance to next time
            #(next_time - $time);

            // Toggle sync_data and wait for sync_done response
            sync_data = ~sync_data;
            @(sync_done);  // Wait for DataIO to complete and toggle sync_done
        end
    end

    final begin
        cosim_cleanup();
    end

endmodule
