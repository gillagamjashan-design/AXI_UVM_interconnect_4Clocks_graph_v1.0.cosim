// Synchronizer/Synchronizer.h
// Unified Synchronizer for lock-step and semaphore-based co-simulation
#ifndef UNIFIED_SYNCHRONIZER_H
#define UNIFIED_SYNCHRONIZER_H

#include <svdpi.h>
#include <string>

//=============================================================================
// Public DPI
//=============================================================================
extern "C" {
    int cosim_init(int instance_id, const char* session, const char* sync_mode_str);
    void cosim_cleanup();
    long long cosim_sync(long long current_time);
}

//=============================================================================
// Implementation-facing declarations
// (These are not meant to be called directly from Verilog)
//=============================================================================
void lockstep_cosim_init_impl(int instance_id, const char* session);
void lockstep_cosim_cleanup_impl();
long long lockstep_cosim_sync_impl(long long current_time);

void semlock_cosim_init_impl(int instance_id, const char* session);
void semlock_cosim_cleanup_impl();
long long semlock_cosim_sync_impl(long long current_time);

#endif // UNIFIED_SYNCHRONIZER_H