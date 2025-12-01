// ==============================================================================
// DataIO.sv - Bidirectional Data Exchange Module
// ==============================================================================
// Description:
//   Manages data exchange between co-simulation instances using shared memory.
//   Synchronizes write and read operations to prevent race conditions.
//
// Parameters:
//   WIDTH_INPUT  - Input data width in bits
//   WIDTH_OUTPUT - Output data width in bits
//   CHANNEL_ID   - Channel identifier for multi-channel systems
//
// Ports:
//   INPUT_DATA  - Data to send to other instance
//   OUTPUT_DATA - Data received from other instance
//   sync_data   - Synchronization trigger from Cosimulator
//   sync_done   - Acknowledgment signal to Cosimulator
//
// Operation:
//   On sync_data edge:
//   1. Pack and write INPUT_DATA to shared memory
//   2. Call barrier to ensure both sides have written
//   3. Read from other instance's buffer
//   4. Unpack to OUTPUT_DATA
//   5. Toggle sync_done to acknowledge completion
// ==============================================================================
`timescale 1ns/1ns

module DataIO #(
    parameter int WIDTH_INPUT   = 256,
    parameter int WIDTH_OUTPUT  = 256,
    parameter int CHANNEL_ID    = 0
) (
    input  logic [WIDTH_INPUT-1:0]  INPUT_DATA,   // Data to send to other side
    output logic [WIDTH_OUTPUT-1:0] OUTPUT_DATA,  // Data received from other side
    input  logic                    sync_data,
    output logic                    sync_done
);

    localparam int NUM_INPUT_WORDS  = (WIDTH_INPUT  + 31) / 32;
    localparam int NUM_OUTPUT_WORDS = (WIDTH_OUTPUT + 31) / 32;

    int input_words  [0:NUM_INPUT_WORDS-1];
    int output_words [0:NUM_OUTPUT_WORDS-1];

    // DPI imports
    import "DPI-C" function void dataio_write(
        input int channel,
        input int data [],
        input int num_words
    );

    import "DPI-C" function void dataio_read(
        input int channel,
        output int data [],
        input int num_words
    );

    import "DPI-C" function void dataio_sync_barrier();

    initial begin
        OUTPUT_DATA = '0;
        sync_done = 0;
    end

    // Write and read on sync_data edge
    always @(sync_data) begin
        // Pack input data into 32-bit words
        for (int i = 0; i < NUM_INPUT_WORDS; i++) begin
            input_words[i] = INPUT_DATA[i*32 +: 32];
        end

        // Write to shared buffer
        dataio_write(CHANNEL_ID, input_words, NUM_INPUT_WORDS);

        // Barrier: ensure both sides have written before either reads
        dataio_sync_barrier();

        // Read from other's buffer
        dataio_read(CHANNEL_ID, output_words, NUM_OUTPUT_WORDS);

        // Unpack to OUTPUT_DATA
        for (int i = 0; i < NUM_OUTPUT_WORDS; i++) begin
            OUTPUT_DATA[i*32 +: 32] = output_words[i];
        end

        // Signal completion
        sync_done = ~sync_done;
    end

endmodule
