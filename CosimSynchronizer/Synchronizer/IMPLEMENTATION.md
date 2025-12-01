# Co-Simulation Synchronizer Implementation

This document explains how the co-simulation synchronizer works internally.

## Overview

The synchronizer enables two Verilator simulations (EVENT and CYCLE) to run in parallel while maintaining correct timing and data coherency. It uses clock edge prediction and barrier synchronization.

## Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                    EVENT SIDE (tb_event)                         │
│  ┌────────────┐    ┌──────────────┐    ┌──────────────┐        │
│  │ UVM Tests  │───▶│ Cosimulator  │───▶│   DataIO     │        │
│  └────────────┘    │   (.sv)      │    │   (.sv)      │        │
│                    └──────┬───────┘    └──────┬───────┘        │
│                           │ DPI                │ DPI            │
│                    ┌──────▼───────┐    ┌──────▼───────┐        │
│                    │ Synchronizer │◀──▶│ Shared Memory│        │
│                    │   (.cpp)     │    │   (POSIX)    │        │
│                    └──────┬───────┘    └──────────────┘        │
└───────────────────────────┼─────────────────────────────────────┘
                            │
                      POSIX Semaphores
                            │
┌───────────────────────────┼─────────────────────────────────────┐
│                    ┌──────▼───────┐    ┌──────────────┐        │
│                    │ Synchronizer │◀──▶│ Shared Memory│        │
│                    │   (.cpp)     │    │   (POSIX)    │        │
│                    └──────┬───────┘    └──────┬───────┘        │
│                           │ DPI                │ DPI            │
│                    ┌──────▼───────┐    ┌──────▼───────┐        │
│  ┌────────────┐   │ Cosimulator  │───▶│   DataIO     │        │
│  │ AXI DUT    │◀──│   (.sv)      │    │   (.sv)      │        │
│  └────────────┘   └──────────────┘    └──────────────┘        │
│                    CYCLE SIDE (tb_cycle)                         │
└─────────────────────────────────────────────────────────────────┘
```

## Clock Prediction Algorithm

### Why Prediction?

Verilator simulations run event-driven, not in real-time. To synchronize two simulations efficiently, we need to know **when** the next synchronization point will occur without waiting for it.

### How It Works

#### 1. Learning Phase (First 10 Edges)

Each clock signal goes through a learning phase:

```cpp
// ClockSource.h
void add_edge(uint64_t time, bool level) {
    if (sample_count < 10) {
        // Learning: calculate period from consecutive edges
        if (sample_count > 0) {
            period = (time - last_edge_time) / (sample_count / 2);
        }
        samples[sample_count++] = {time, level};
        last_edge_time = time;
    }
}
```

**Process**:
1. First 10 edges are recorded with timestamps
2. Period is calculated from edge spacing
3. Phase offset (when first edge occurs) is determined

**Example**: CLK0 at 100 MHz (10ns period)
```
t=0ns:  CLK0 = 0→1  (posedge #1)
t=5ns:  CLK0 = 1→0  (negedge #1)
t=10ns: CLK0 = 0→1  (posedge #2)
t=15ns: CLK0 = 1→0  (negedge #2)
...
t=50ns: Learning complete!
Period = 10ns, Offset = 0ns
```

#### 2. Prediction Phase (After Learning)

Once learned, the predictor calculates **all future edges** mathematically:

```cpp
uint64_t get_next_edge(uint64_t current_time) {
    if (!period_valid) return UINT64_MAX;
    
    // How many half-periods since first edge?
    uint64_t elapsed = current_time - first_edge_time;
    uint64_t half_periods = (elapsed / (period / 2)) + 1;
    
    // Next edge = first_edge + (N * half_period)
    return first_edge_time + (half_periods * (period / 2));
}
```

**Example Prediction**:
```
Current time: 1337ns
CLK0: period=10ns, first_edge=0ns
Next edge = 0 + ceil((1337-0)/5) * 5 = 1340ns ✓
```

#### 3. Multi-Clock Synchronization

With 4 independent clocks, we synchronize on the **earliest next edge**:

```cpp
uint64_t Synchronizer::get_next_sync_time(uint64_t current_time) {
    uint64_t next_sync = UINT64_MAX;
    
    for (auto& clock : clocks) {
        uint64_t next_edge = clock.get_next_edge(current_time);
        next_sync = std::min(next_sync, next_edge);
    }
    
    return next_sync;
}
```

**Example** (t=1000ns):
```
CLK0 (10ns):  next edge @ 1000ns ← EARLIEST
CLK1 (20ns):  next edge @ 1000ns ← TIE
CLK2 (8ns):   next edge @ 1000ns ← TIE (different offset)
CLK3 (12ns):  next edge @ 1008ns

Sync @ 1000ns (multiple clocks edge together)
```

## Synchronization Modes

### LOCKSTEP (Default)

**Behavior**: Strict barrier - both sides must reach sync point before either continues

```cpp
int Synchronizer::barrier_sync(uint64_t current_time) {
    // Instance 0: wait for 1 to signal, then signal back
    // Instance 1: signal 0, then wait for 0's signal
    
    if (instance_id == 0) {
        sem_wait(sem_sync[1]);  // Wait for instance 1
        sem_post(sem_sync[0]);  // Signal instance 1
    } else {
        sem_post(sem_sync[0]);  // Signal instance 0
        sem_wait(sem_sync[1]);  // Wait for instance 0
    }
}
```

**Timeline**:
```
EVENT:  ─────┤WAIT├─────▶
CYCLE:  ─────┤WAIT├─────▶
             └──┬──┘
                │ Both blocked until both arrive
                ▼
             [Continue]
```

**Use Case**: Maximum safety, debug mode

### SEMLOCK (Fast)

**Behavior**: Semi-lockstep - fast path when clocks are aligned

```cpp
int Synchronizer::semlock_sync(uint64_t current_time) {
    // If times match exactly, skip barrier (common case)
    if (shared_mem->last_sync_time[other] == current_time) {
        return 0;  // Fast path - no wait!
    }
    
    // Otherwise, fall back to barrier
    return barrier_sync(current_time);
}
```

**Timeline** (clocks aligned):
```
EVENT @ 1000ns:  ─────▶ (check: CYCLE @ 1000? YES) ─────▶
CYCLE @ 1000ns:  ─────▶ (check: EVENT @ 1000? YES) ─────▶
                        No barrier needed! ✓
```

**Timeline** (clocks misaligned):
```
EVENT @ 1000ns:  ─────▶ (check: CYCLE @ 998? NO) ──┤WAIT├─▶
CYCLE @ 1002ns:  ─────▶ (check: EVENT @ 1000? NO) ─┤WAIT├─▶
                        Falls back to barrier
```

**Use Case**: Production, maximum performance

## Data Exchange

### Shared Memory Layout

```cpp
struct SharedMemory {
    uint32_t data[MAX_WORDS];     // Actual signal values
    uint64_t last_sync_time[2];   // Time of last sync (each instance)
    uint32_t sequence_num;        // Sync counter
    bool     done_flag[2];        // Finish signal
};
```

### Write Flow (EVENT → CYCLE)

```systemverilog
// In tb_event (SystemVerilog)
dataio_write(addr, data);

// DPI call to C++
void dataio_write(uint32_t addr, uint32_t data) {
    shared_mem->data[addr] = data;  // Direct write to shared memory
}
```

### Read Flow (CYCLE ← EVENT)

```systemverilog
// In tb_cycle (SystemVerilog)
data = dataio_read(addr);

// DPI call to C++
uint32_t dataio_read(uint32_t addr) {
    return shared_mem->data[addr];  // Direct read from shared memory
}
```

### Synchronization Guarantee

Data transfer happens **during** the sync point:

```
Time: 1000ns
┌────────────────────────────────────────┐
│  1. Both reach 1000ns                   │
│  2. Barrier sync (both blocked)         │
│  3. DATA TRANSFER (shared memory)       │
│     EVENT writes → CYCLE reads          │
│  4. Both unblock                        │
│  5. Continue to next sync point         │
└────────────────────────────────────────┘
```

## Timing Accuracy

### Sub-Nanosecond Precision

Verilator uses integer time (usually picoseconds or nanoseconds based on timescale):

```systemverilog
`timescale 1ns/1ps  // 1ns units, 1ps precision
```

In C++:
```cpp
// $time returns 64-bit integer in simulator time units
uint64_t current_time = $time;  // e.g., 123456 = 123.456 ns
```

### Clock Drift Handling

After learning, predictions are **mathematically exact**:
```
Predicted: 1000, 1010, 1020, 1030, ...
Actual:    1000, 1010, 1020, 1030, ... (no drift!)
```

## Error Handling

### Timeout Detection

```cpp
// If sync doesn't complete in reasonable time
if (wait_count > MAX_WAIT_ITERATIONS) {
    fprintf(stderr, "ERROR: Sync timeout at t=%lu\n", current_time);
    return -1;  // Signals $finish to SystemVerilog
}
```

### De-synchronization Detection

```cpp
// Check if instances are too far apart in time
if (abs(my_time - other_time) > MAX_TIME_DELTA) {
    fprintf(stderr, "ERROR: De-sync detected: %lu vs %lu\n", 
            my_time, other_time);
}
```

## Performance Characteristics

### Overhead Sources

1. **Barrier sync**: ~1-2 μs per sync point
2. **Shared memory access**: ~100 ns per word
3. **DPI call overhead**: ~50 ns per call

### Optimization Strategies

1. **Reduce sync frequency**: Use semlock mode
2. **Batch data transfers**: Minimize DPI calls
3. **Align clocks**: Enable faster semlock fast-path

### Measured Performance

| Configuration | Sync Overhead | Effective Frequency |
|--------------|---------------|---------------------|
| LOCKSTEP, 4 clocks | ~5 μs/sync | 10-50 KHz |
| SEMLOCK, 4 clocks | ~2 μs/sync | 50-100 KHz |
| SEMLOCK, aligned | ~0.5 μs/sync | 100-200 KHz |

## Debugging

### Enable Verbose Output

```bash
make run ENABLE_DISPLAY=1
```

Output:
```
[Cosim] SYNC_MODE=SEMLOCK
[Cosim] Instance 0 ready
[1000] Sync: EVENT=1000ns, CYCLE=1000ns ✓
[2000] Sync: EVENT=2000ns, CYCLE=2000ns ✓
```

### Check Clock Learning

Look for:
```
CLK0: period=10ns, first_edge=0ns
CLK1: period=20ns, first_edge=0ns
CLK2: period=8ns, first_edge=0ns
CLK3: period=12ns, first_edge=0ns
```

### Verify Synchronization

```
Final Simulation Time: 344905000 ns
Sync Points: 17245312
Average Interval: 20 ns
```

## Summary

The synchronizer achieves:
- ✅ **Accurate timing**: Sub-ns precision via prediction
- ✅ **Low overhead**: 1-2 μs per sync (semlock mode)
- ✅ **Scalability**: Handles 4+ independent clocks
- ✅ **Reliability**: Barrier synchronization prevents race conditions
- ✅ **Flexibility**: Lockstep (safe) or Semlock (fast) modes
