# SyncEventGenerator Configuration

## SYNC_MODE Options

Edit `tb/SyncEventGenerator.sv` and change the `SYNC_MODE` localparam:

```systemverilog
localparam SYNC_MODE = 0;  // Change this value
```

### Available Modes

| Mode | Name | Behavior |
|------|------|----------|
| 0 | ALL_EDGES | Toggle on every edge of any clock (clk0/1/2/3) |
| 1 | POSEDGE_ALL | Toggle on posedge of any clock |
| 2 | NEGEDGE_ALL | Toggle on negedge of any clock |
| 3 | POSEDGE_CLK0 | Toggle only on posedge of clk0 |
| 4 | POSEDGE_CLK1 | Toggle only on posedge of clk1 |
| 5 | POSEDGE_CLK2 | Toggle only on posedge of clk2 |
| 6 | POSEDGE_CLK3 | Toggle only on posedge of clk3 |

## Clock Access

Uses XMR (cross-module reference) to access clocks from tb_top:
```systemverilog
wire clk0 = tb_top.clk0;
wire clk1 = tb_top.clk1;
wire clk2 = tb_top.clk2;
wire clk3 = tb_top.clk3;
```

## Pattern Learning

The optimized synchronizer learns the sync_event pattern:
- Observes edges for up to 2000 clock cycles
- Pattern must repeat at least 5 times
- If pattern not found → ERROR and QUIT

See: `CosimSynchronizer/Synchronizer.Optimization/PATTERN_LEARNING.md`

## Examples

### Fastest Sync (Most Events)
```systemverilog
localparam SYNC_MODE = 0;  // ALL_EDGES
// Result: Very frequent sync events (every 2ns with default clocks)
```

### Moderate Sync
```systemverilog
localparam SYNC_MODE = 1;  // POSEDGE_ALL
// Result: Moderate frequency (posedges only)
```

### Conservative Sync (Slowest Clock)
```systemverilog
localparam SYNC_MODE = 4;  // POSEDGE_CLK1
// Result: Sync only on clk1 posedge (slowest clock = 50MHz = 20ns)
```

### Single Clock Sync
```systemverilog
localparam SYNC_MODE = 3;  // POSEDGE_CLK0
// Result: Sync only on clk0 posedge (100MHz = 10ns)
```
