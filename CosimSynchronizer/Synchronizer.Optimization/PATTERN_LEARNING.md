# Pattern Learning Enhancement for Optimized Synchronizer

## Problem Statement

In complex multi-clock co-simulation scenarios, clock patterns may not be simple periodic signals. When multiple clocks contribute to trigger conditions through user-defined patterns, the repetition cycle may span 20-30 or more edges before the pattern repeats.

### Simple vs Complex Patterns

**Simple Clock Pattern (5 edges sufficient):**
```
clk_a: ___/‾‾‾\___/‾‾‾\___  (Period = 10ns, repeats every 2 edges)
Pattern learned after 5 edges: Clear 10ns period
```

**Complex Multi-Clock Pattern (20-30 edges needed):**
```
clk_a: ___/‾‾‾\___/‾‾‾\___/‾‾‾\___/‾‾‾\___
clk_b: _____/‾‾‾‾‾\______/‾‾‾‾‾\______/‾‾
clk_c: ___________/‾‾‾‾‾‾‾\___________/‾‾
clk_d: __/‾\__/‾\__/‾\__/‾\__/‾\__/‾\__/‾

Trigger = (clk_a.posedge && clk_b==1) || (clk_c.negedge && clk_d.posedge)

Pattern may repeat only after 20+ edges when all clocks align
```

## Current Implementation Issues

### Non-Optimized Synchronizer
- Uses fixed 5-edge observation window
- Works well for simple periodic clocks
- May miss complex patterns
- No predictive optimization

### Optimized Synchronizer (Current)
- Same 5-edge window assumption
- Attempts pattern prediction
- **Problem**: Insufficient history for complex patterns
- May make incorrect predictions leading to synchronization errors

## Enhanced Pattern Learning Algorithm

### Configuration Parameters

```cpp
// Pattern learning configuration
#define PATTERN_LEARN_MIN_EDGES        5       // Minimum edges before attempting prediction
#define PATTERN_LEARN_SAFE_EDGES       30      // Safe edge count for simple patterns
#define PATTERN_LEARN_MAX_EDGES        2000    // Maximum edges to learn pattern (hard limit)
#define PATTERN_LEARN_MAX_HISTORY      2000    // Maximum edge history to maintain
#define PATTERN_MIN_REPETITIONS        5       // Minimum pattern repetitions required
#define PATTERN_CONFIDENCE_THRESH      0.95    // Confidence threshold for predictions
```

### Hard Constraint: 2000 Clock Cycles

**Critical Requirement:**
- Pattern MUST be detectable within 2000 clock edges
- Pattern MUST repeat at least 5 times within 2000 edges
- If no valid pattern found after 2000 edges → **ERROR and QUIT**

**Rationale:**
```
If pattern length = L edges
Then: L * 5 repetitions ≤ 2000 edges
Therefore: Maximum pattern length = 400 edges

Examples:
- Simple clock (L=2):   2 * 5 = 10 edges needed      ✓ OK
- Complex (L=50):      50 * 5 = 250 edges needed     ✓ OK  
- Very complex (L=400): 400 * 5 = 2000 edges needed  ✓ OK (limit)
- TOO COMPLEX (L=500):  500 * 5 = 2500 edges needed  ✗ FAIL (exceeds 2000)
```

**Error Condition:**
```cpp
if (observation_count >= PATTERN_LEARN_MAX_EDGES && !pattern_stable) {
    std::cerr << "===============================================" << std::endl;
    std::cerr << "PATTERN LEARNING FAILURE" << std::endl;
    std::cerr << "===============================================" << std::endl;
    std::cerr << "Unable to detect repeating pattern after " 
              << PATTERN_LEARN_MAX_EDGES << " clock edges." << std::endl;
    std::cerr << "Pattern must repeat at least " << PATTERN_MIN_REPETITIONS 
              << " times within " << PATTERN_LEARN_MAX_EDGES << " edges." << std::endl;
    std::cerr << "" << std::endl;
    std::cerr << "Possible causes:" << std::endl;
    std::cerr << "1. User-defined trigger pattern is too complex" << std::endl;
    std::cerr << "2. Clock relationships are non-deterministic" << std::endl;
    std::cerr << "3. Pattern length exceeds " 
              << (PATTERN_LEARN_MAX_EDGES / PATTERN_MIN_REPETITIONS) 
              << " edges" << std::endl;
    std::cerr << "" << std::endl;
    std::cerr << "Actions required:" << std::endl;
    std::cerr << "- Simplify trigger logic" << std::endl;
    std::cerr << "- Use simpler clock relationships" << std::endl;
    std::cerr << "- Reduce number of contributing clocks" << std::endl;
    std::cerr << "- Check for random/non-deterministic behavior" << std::endl;
    std::cerr << "===============================================" << std::endl;
    
    // Quit simulation
    exit(1);
}
```

### Adaptive Learning Window

```cpp
struct PatternLearner {
    // Edge history
    std::deque<EdgeEvent> edge_history;  // Last N edges
    
    // Pattern detection
    int min_pattern_length;              // Minimum detected pattern length
    int confirmed_pattern_length;        // Confirmed repeating pattern length
    int observation_count;               // Edges observed so far
    
    // Prediction confidence
    double pattern_confidence;           // 0.0 to 1.0
    bool pattern_stable;                 // Pattern confirmed stable
    
    // Statistics
    int successful_predictions;
    int failed_predictions;
};
```

### Learning Phases

#### Phase 1: Initial Observation (0-5 edges)
```
- Collect edge events without prediction
- Build initial history
- No optimization attempted
- Safe fallback mode
```

#### Phase 2: Pattern Detection (5-30 edges)
```
- Analyze edge sequences for patterns
- Look for:
  * Simple periodic patterns (period 2-10 edges)
  * Complex multi-clock correlations
  * Irregular but predictable sequences
- Calculate pattern length
- Measure confidence
```

#### Phase 3: Validation (30-60 edges)
```
- Confirm detected pattern repeats
- Compare predictions vs actual edges
- Update confidence metrics
- Identify false patterns
```

#### Phase 4: Optimization (60+ edges)
```
- High confidence: Use predictive synchronization
- Medium confidence: Conservative prediction
- Low confidence: Fall back to safe mode
```

### Pattern Detection Algorithm

```cpp
int detect_pattern_length(const std::deque<EdgeEvent>& history, int observation_count) {
    if (history.size() < PATTERN_LEARN_MIN_EDGES) {
        return -1;  // Insufficient data
    }
    
    // Calculate maximum pattern length we can verify
    // Must have at least PATTERN_MIN_REPETITIONS (5) repetitions
    int max_pattern_len = history.size() / PATTERN_MIN_REPETITIONS;
    
    // Try pattern lengths from 2 to max_pattern_len
    for (int len = 2; len <= max_pattern_len; len++) {
        if (verify_pattern_repeats(history, len, PATTERN_MIN_REPETITIONS)) {
            return len;
        }
    }
    
    // Check if we've exceeded the learning limit
    if (observation_count >= PATTERN_LEARN_MAX_EDGES) {
        // CRITICAL: Pattern not found within 2000 edges
        return -2;  // Special code indicating fatal error
    }
    
    return -1;  // No pattern found yet, continue learning
}

bool verify_pattern_repeats(const std::deque<EdgeEvent>& history, int pattern_len, int min_reps) {
    if (history.size() < pattern_len * min_reps) {
        return false;
    }
    
    // Must verify at least 5 complete repetitions
    if (min_reps < PATTERN_MIN_REPETITIONS) {
        return false;
    }
    
    // Compare pattern across all repetitions
    int matches = 0;
    int comparisons = 0;
    
    // Compare each repetition against the first pattern
    for (int rep = 1; rep < min_reps; rep++) {
        for (int i = 0; i < pattern_len; i++) {
            int idx1 = i;
            int idx2 = i + (rep * pattern_len);
            
            if (idx2 >= history.size()) break;
            
            comparisons++;
            if (edges_match(history[idx1], history[idx2])) {
                matches++;
            }
        }
    }
    
    double match_ratio = (double)matches / comparisons;
    return match_ratio >= PATTERN_CONFIDENCE_THRESH;
}
```

### Adaptive Synchronization Strategy

```cpp
long long adaptive_sync(long long current_time, PatternLearner& learner) {
    // Record this edge
    learner.edge_history.push_back({current_time, get_active_clocks()});
    learner.observation_count++;
    
    // Trim history if too large
    if (learner.edge_history.size() > PATTERN_LEARN_MAX_HISTORY) {
        learner.edge_history.pop_front();
    }
    
    // Phase 1: Initial observation
    if (learner.observation_count < PATTERN_LEARN_MIN_EDGES) {
        return safe_sync(current_time);  // No prediction
    }
    
    // Phase 2: Pattern detection
    if (!learner.pattern_stable && 
        learner.observation_count >= PATTERN_LEARN_MIN_EDGES) {
        
        int pattern_len = detect_pattern_length(learner.edge_history, learner.observation_count);
        
        // Check for fatal error (pattern too complex)
        if (pattern_len == -2) {
            std::cerr << "===============================================" << std::endl;
            std::cerr << "FATAL: PATTERN LEARNING FAILURE" << std::endl;
            std::cerr << "===============================================" << std::endl;
            std::cerr << "Unable to detect repeating pattern after " 
                      << PATTERN_LEARN_MAX_EDGES << " clock edges." << std::endl;
            std::cerr << "Pattern must repeat at least " << PATTERN_MIN_REPETITIONS 
                      << " times within " << PATTERN_LEARN_MAX_EDGES << " edges." << std::endl;
            std::cerr << "" << std::endl;
            std::cerr << "Maximum supported pattern length: " 
                      << (PATTERN_LEARN_MAX_EDGES / PATTERN_MIN_REPETITIONS) 
                      << " edges" << std::endl;
            std::cerr << "" << std::endl;
            std::cerr << "User action required:" << std::endl;
            std::cerr << "- Simplify trigger pattern/logic" << std::endl;
            std::cerr << "- Use fewer contributing clocks" << std::endl;
            std::cerr << "- Verify pattern is deterministic" << std::endl;
            std::cerr << "===============================================" << std::endl;
            exit(1);  // Terminate simulation
        }
        
        if (pattern_len > 0) {
            learner.confirmed_pattern_length = pattern_len;
            learner.pattern_confidence = calculate_confidence(learner.edge_history, pattern_len);
            
            std::cout << "[Pattern Learning] Pattern detected: length=" << pattern_len 
                      << " edges, confidence=" << learner.pattern_confidence 
                      << ", learned in " << learner.observation_count << " edges" << std::endl;
            
            if (learner.pattern_confidence >= PATTERN_CONFIDENCE_THRESH) {
                learner.pattern_stable = true;
                std::cout << "[Pattern Learning] Pattern confirmed stable, enabling optimization" << std::endl;
            }
        }
    }
    
    // Phase 3 & 4: Optimized sync if pattern is stable
    if (learner.pattern_stable) {
        long long predicted_next = predict_next_edge(learner);
        
        // Validate prediction
        long long actual_next = get_actual_next_edge();
        
        if (predicted_next == actual_next) {
            learner.successful_predictions++;
            return predicted_sync(predicted_next);  // Fast path
        } else {
            learner.failed_predictions++;
            
            // Too many failures? Relearn pattern
            double success_rate = (double)learner.successful_predictions / 
                                 (learner.successful_predictions + learner.failed_predictions);
            
            if (success_rate < 0.9) {
                learner.pattern_stable = false;
                learner.observation_count = 0;
                std::cerr << "[Pattern Learning] Pattern changed, relearning..." << std::endl;
            }
            
            return safe_sync(current_time);  // Fall back
        }
    }
    
    // Default: safe synchronization
    return safe_sync(current_time);
}
```

## Configuration Guidelines

### For Simple Clocks (1-4 clocks, regular periods)
```cpp
#define PATTERN_LEARN_MIN_EDGES     5
#define PATTERN_LEARN_SAFE_EDGES    10
```
- Fast learning
- Quick optimization
- Suitable for most single-clock scenarios

### For Complex Patterns (Multi-clock triggers, irregular patterns)
```cpp
#define PATTERN_LEARN_MIN_EDGES     10
#define PATTERN_LEARN_SAFE_EDGES    30
#define PATTERN_LEARN_MAX_HISTORY   100
```
- Extended observation period
- Higher confidence requirement
- Better for complex scenarios

### For Extremely Complex Patterns (User-defined triggers, 4+ clocks)
```cpp
#define PATTERN_LEARN_MIN_EDGES     20
#define PATTERN_LEARN_SAFE_EDGES    50
#define PATTERN_LEARN_MAX_HISTORY   200
#define PATTERN_CONFIDENCE_THRESH   0.98
```
- Maximum observation period
- Very high confidence threshold
- Handles worst-case complexity

## Implementation Notes

### Trade-offs

**Longer Learning Period:**
- ✅ More accurate pattern detection
- ✅ Fewer false predictions
- ✅ Better for complex multi-clock scenarios
- ❌ Slower startup
- ❌ More memory for history
- ❌ Initial simulation runs slower

**Shorter Learning Period:**
- ✅ Faster optimization
- ✅ Less memory usage
- ✅ Quick startup
- ❌ May miss complex patterns
- ❌ More prediction errors
- ❌ Potential synchronization issues

### Recommended Defaults

For the AXI Interconnect 4-clock design:
```cpp
#define PATTERN_LEARN_MIN_EDGES     10     // 4 clocks * 2.5 edges each
#define PATTERN_LEARN_SAFE_EDGES    40     // 4 clocks * 10 edges each  
#define PATTERN_LEARN_MAX_EDGES     2000   // Hard limit: 2000 clock cycles
#define PATTERN_LEARN_MAX_HISTORY   2000   // Keep full history until pattern found
#define PATTERN_MIN_REPETITIONS     5      // Must see 5 complete repetitions
#define PATTERN_CONFIDENCE_THRESH   0.95   // 95% confidence required
```

**Maximum Pattern Complexity:**
- Pattern length ≤ 400 edges (2000 / 5 repetitions)
- This handles even extremely complex multi-clock scenarios
- Beyond this, user must simplify the trigger logic

## Testing and Validation

### Unit Tests

1. **Simple Pattern Test**: Single clock, 10ns period
   - Pattern length: 2 edges
   - Expected detection: < 20 edges (5 repetitions)
   - Confidence: > 0.99
   - Status: ✓ Well within 2000 edge limit

2. **Dual Clock Test**: Two clocks, different periods
   - Pattern length: ~10-20 edges
   - Expected detection: < 100 edges
   - Confidence: > 0.95
   - Status: ✓ Well within 2000 edge limit

3. **Complex 4-Clock Test**: Four clocks with AND/OR logic
   - Pattern length: ~50-100 edges
   - Expected detection: < 500 edges
   - Confidence: > 0.90
   - Status: ✓ Within 2000 edge limit

4. **Maximum Complexity Test**: Pattern length = 400 edges
   - Required edges: 400 * 5 = 2000 edges
   - Expected detection: Exactly at 2000 edge limit
   - Confidence: > 0.95
   - Status: ✓ At limit (acceptable)

5. **Too Complex Test**: Pattern length = 500 edges
   - Required edges: 500 * 5 = 2500 edges
   - Expected: **ERROR and QUIT at 2000 edges**
   - Status: ✗ Exceeds limit (user must simplify)

6. **Non-Deterministic Test**: Random/changing pattern
   - No repeating pattern found
   - Expected: **ERROR and QUIT at 2000 edges**
   - Message: "Pattern is non-deterministic or too complex"

### Error Message Testing

Test that appropriate error messages are generated:
```
Pattern length 100:  5 reps * 100 = 500 edges   → OK (< 2000)
Pattern length 200:  5 reps * 200 = 1000 edges  → OK (< 2000)
Pattern length 400:  5 reps * 400 = 2000 edges  → OK (= 2000)
Pattern length 401:  5 reps * 401 = 2005 edges  → FAIL (> 2000) → ERROR
No pattern:          No repetition detected     → FAIL at 2000  → ERROR
```

### Performance Metrics

```
Metric                      | Target           | Hard Limit
----------------------------|------------------|-------------
Pattern detection accuracy  | > 95%            | Must detect
False prediction rate       | < 5%             | N/A
Startup overhead            | < 100 edges      | < 2000 edges (FATAL)
Pattern repetitions         | ≥ 5              | Exactly 5 required
Maximum pattern length      | < 200 edges      | ≤ 400 edges (2000/5)
Memory footprint            | < 20KB           | < 200KB (2000 edges)
Prediction speedup          | 2-5x after learn | N/A
```

**Critical Constraints:**
- ✓ Pattern MUST be detectable within 2000 clock edges
- ✓ Pattern MUST repeat at least 5 times
- ✗ If not met → **SIMULATION TERMINATED** with error message

## Future Enhancements

1. **Machine Learning Integration**: Use LSTM for complex pattern prediction
2. **Dynamic Window Sizing**: Automatically adjust learning window based on pattern complexity
3. **Multi-Pattern Support**: Handle scenarios where pattern changes over time
4. **Hierarchical Learning**: Learn patterns at different time scales
5. **Confidence Visualization**: Dashboard showing pattern learning progress

## Summary

The enhanced pattern learning algorithm provides:
- ✅ Adaptive learning window (5-400 edges max pattern length)
- ✅ Confidence-based optimization (95% threshold)
- ✅ Safe fallback for complex patterns
- ✅ Configurable for different scenarios
- ✅ Robust to pattern changes
- ✅ Suitable for multi-clock user-defined triggers
- ✅ **Hard 2000-edge limit with 5 repetition requirement**
- ✅ **Automatic error detection and simulation termination for too-complex patterns**

### Key Constraints

1. **Maximum Pattern Length**: 400 edges (2000 / 5 repetitions)
2. **Minimum Repetitions**: 5 complete pattern cycles required
3. **Learning Timeout**: 2000 clock edges maximum
4. **Error Handling**: Automatic quit with diagnostic message

### User Responsibilities

If pattern learning fails (after 2000 edges):
- ✓ Simplify trigger logic
- ✓ Reduce number of contributing clocks  
- ✓ Use simpler clock relationships
- ✓ Verify pattern is deterministic (not random)
- ✓ Check for bugs in trigger condition logic

This addresses the limitation where simple 5-edge observation is insufficient for complex multi-clock patterns, while ensuring the system doesn't waste resources on pathologically complex or non-deterministic patterns that would never converge.
