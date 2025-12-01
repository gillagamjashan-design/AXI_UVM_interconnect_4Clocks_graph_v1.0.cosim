#!/usr/bin/env python3
"""
AXI UVM Interconnect Benchmark Runner
Correct implementation with persistent builds and clean output
"""

import os
import sys
import json
import subprocess
import time
import argparse
from pathlib import Path
from datetime import datetime
from multiprocessing import Pool

BASE_DIR = Path(os.environ.get('AXI_UVM_BASE_DIR', os.getcwd()))
BENCHMARK_DIR = BASE_DIR / 'benchmark_results'

class BenchmarkRunner:
    def __init__(self, args):
        self.args = args
        self.base_dir = BASE_DIR
        self.bench_dir = BENCHMARK_DIR
        self.mono_dir = self.bench_dir / 'tb_mono'
        self.cosim_dir = self.bench_dir / 'tb_cosim'
        self.dashboard_lib = self.bench_dir / 'libdashboard.so'
        self.results_dir = self.bench_dir / args.output_dir
        self.results = []
        
        # Create benchmark_results if needed
        self.bench_dir.mkdir(exist_ok=True)
        
    def get_build_config(self):
        """Get build configuration from current arguments"""
        return {
            'graphical': self.args.graphical,
            'optimized_sync': self.args.optimized_sync,
            'align_clocks': self.args.align_clocks,
            'no_vcd': self.args.no_vcd,
            'timestamp': datetime.now().isoformat()
        }
    
    def needs_rebuild(self, env_dir, config):
        """Check if environment needs rebuild"""
        config_file = env_dir / 'build_config.json'
        
        if self.args.force_rebuild:
            return True
            
        if not config_file.exists():
            return True
        
        if not (env_dir / 'Makefile').exists():
            return True
        
        # Load old config
        try:
            with open(config_file) as f:
                old_config = json.load(f)
        except:
            return True
        
        # Compare compile-time options
        compile_opts = ['graphical', 'optimized_sync', 'align_clocks', 'no_vcd']
        for opt in compile_opts:
            if old_config.get(opt) != config.get(opt):
                print(f"Rebuild needed: {opt} changed from {old_config.get(opt)} to {config.get(opt)}")
                return True
        
        return False
    
    def save_build_config(self, env_dir, config):
        """Save build configuration"""
        config_file = env_dir / 'build_config.json'
        with open(config_file, 'w') as f:
            json.dump(config, f, indent=2)
    
    def build_dashboard(self):
        """Build dashboard library if needed"""
        if self.dashboard_lib.exists() and not self.args.force_rebuild:
            print("Dashboard library exists")
            return
        
        print("Building dashboard library...")
        dashboard_src = self.base_dir / 'dashboard_hw'
        
        env = os.environ.copy()
        if self.args.graphical:
            env['GRAPHICAL_DISP'] = '1'
            env['DISPLAY_MULTITHREADED'] = '1'
        
        result = subprocess.run(
            'make clean && make',
            shell=True,
            cwd=dashboard_src,
            env=env,
            capture_output=True,
            text=True
        )
        
        if result.returncode != 0:
            print(f"Dashboard build failed:\n{result.stderr}")
            sys.exit(1)
        
        # Copy to benchmark_results
        import shutil
        shutil.copy(dashboard_src / 'libdashboard.so', self.dashboard_lib)
        print(f"Dashboard library: {self.dashboard_lib}")
    
    def build_environment(self, env_type):
        """Build mono or cosim environment"""
        env_dir = self.mono_dir if env_type == 'mono' else self.cosim_dir
        config = self.get_build_config()
        
        if not self.needs_rebuild(env_dir, config):
            print(f"{env_type} environment already built with correct settings")
            return
        
        print(f"Building {env_type} environment...")
        
        # Set environment variables
        env = os.environ.copy()
        env['AXI_UVM_BASE_DIR'] = str(self.base_dir)
        if self.args.optimized_sync:
            env['USE_OPTIMIZED_SYNC'] = '1'
        
        # Set output directory for makefile generators
        env_var_name = f'TB_{env_type.upper()}_OUTPUT_DIR'
        env[env_var_name] = str(env_dir)
        
        # Generate Makefile if needed
        if not env_dir.exists() or not (env_dir / 'Makefile').exists():
            script_name = 'monoMakefile.py' if env_type == 'mono' else 'cosimMakefile.py'
            
            # Run the generator script directly
            result = subprocess.run(
                f'python3 scripts/{script_name}',
                shell=True,
                cwd=self.base_dir,
                env=env,
                capture_output=True,
                text=True
            )
            
            if result.returncode != 0:
                print(f"Failed to create {env_type} environment:\n{result.stderr}")
                sys.exit(1)
        
        # Compile
        print(f"Compiling {env_type}...")
        make_args = []
        if self.args.graphical:
            make_args.append('GRAPHICAL_DISP=1')
        if self.args.align_clocks:
            make_args.append('ALIGN_CLOCKS=1')
        
        result = subprocess.run(
            f'make compile {" ".join(make_args)}',
            shell=True,
            cwd=env_dir,
            env=env,
            capture_output=True,
            text=True
        )
        
        if result.returncode != 0:
            print(f"{env_type} compile failed:\n{result.stderr}")
            sys.exit(1)
        
        # Save config
        self.save_build_config(env_dir, config)
        print(f"{env_type} environment built successfully")
    
    def setup_environments(self):
        """Setup all needed environments"""
        # Build dashboard
        self.build_dashboard()
        
        # Build mono if needed
        if not self.args.cosim_only:
            self.build_environment('mono')
        
        # Build cosim if needed  
        if not self.args.mono_only:
            self.build_environment('cosim')
    
    def run_single_test(self, test_config):
        """Run a single test and capture output to .log file"""
        env_type, test_name, make_args, description = test_config
        
        env_dir = self.mono_dir if env_type == 'mono' else self.cosim_dir
        log_file = self.results_dir / f"{test_name}.log"
        
        print(f"\nRunning: {test_name}")
        print(f"  {description}")
        
        start_time = time.time()
        
        # Run test, output to log file
        cmd = f"cd {env_dir} && make run {make_args}"
        with open(log_file, 'w') as f:
            f.write(f"# Test: {test_name}\n")
            f.write(f"# Description: {description}\n")
            f.write(f"# Command: {cmd}\n")
            f.write(f"# Started: {datetime.now().isoformat()}\n")
            f.write("="*70 + "\n\n")
            f.flush()
            
            result = subprocess.run(
                cmd,
                shell=True,
                stdout=f,
                stderr=subprocess.STDOUT
            )
        
        wall_time = time.time() - start_time
        
        # Parse log for results
        passed = result.returncode == 0
        sim_time = self.extract_sim_time(log_file)
        
        result_data = {
            'name': test_name,
            'description': description,
            'passed': passed,
            'wall_time_s': round(wall_time, 2),
            'sim_time_ns': sim_time,
            'log_file': str(log_file.relative_to(self.bench_dir))
        }
        
        status = "✅ PASSED" if passed else "❌ FAILED"
        print(f"  {status} - Wall: {wall_time:.2f}s, Sim: {sim_time} ns")
        
        return result_data
    
    def extract_sim_time(self, log_file):
        """Extract simulation time from log"""
        try:
            with open(log_file) as f:
                for line in f:
                    if 'Simulation complete' in line or 'sim_time_ns' in line:
                        # Try to parse time
                        import re
                        match = re.search(r'(\d+)\s*ns', line)
                        if match:
                            return int(match.group(1))
        except:
            pass
        return 0
    
    def generate_tests(self):
        """Generate list of tests to run"""
        tests = []
        
        if self.args.no_regress:
            # Single test
            if self.args.test:
                # User specified test name
                test_name = self.args.test.replace('.log', '')
            else:
                # Generate test name
                test_name = f"{'mono' if self.args.mono_only else 'cosim'}_txn{self.args.txn}"
                if self.args.graphical:
                    test_name += "_graphical"
            
            make_args = [
                f"TEST={self.args.test_type}",
                f"TXN={self.args.txn}",
                f"TXN_GAP={self.args.txn_gap}",
                f"UVM_DEBUG={self.args.uvm_verbosity}"
            ]
            
            if self.args.graphical:
                make_args.append("GRAPHICAL_DISP=1")
            
            env_type = 'mono' if self.args.mono_only else 'cosim'
            tests.append((env_type, test_name, " ".join(make_args), "Single test run"))
            
        elif self.args.quick:
            # Quick subset - no VCD, no graphics
            base_args = [
                f"TEST={self.args.test_type}",
                f"TXN={self.args.txn}",
                "UVM_DEBUG=0"
            ]
            
            if not self.args.mono_only:
                tests.append(('mono', 'mono_baseline', " ".join(base_args), "Mono baseline"))
            
            if not self.args.cosim_only:
                tests.append(('cosim', 'cosim_baseline', " ".join(base_args), "Cosim baseline"))
        
        else:  # full
            # Full regression - multiple configurations
            txn_counts = [100, 1000, 5000]
            gaps = [0, 1000]
            
            for txn in txn_counts:
                for gap in gaps:
                    base_args = [
                        f"TEST={self.args.test_type}",
                        f"TXN={txn}",
                        f"TXN_GAP={gap}",
                        "UVM_DEBUG=0"
                    ]
                    
                    name_suffix = f"txn{txn}_gap{gap}"
                    
                    if not self.args.cosim_only:
                        tests.append((
                            'mono',
                            f'mono_{name_suffix}',
                            " ".join(base_args),
                            f"Mono: TXN={txn}, GAP={gap}"
                        ))
                    
                    if not self.args.mono_only:
                        tests.append((
                            'cosim',
                            f'cosim_{name_suffix}',
                            " ".join(base_args),
                            f"Cosim: TXN={txn}, GAP={gap}"
                        ))
        
        return tests
    
    def list_tests(self):
        """List tests that will be run"""
        tests = self.generate_tests()
        
        print("\n" + "="*70)
        print(f"TESTS THAT WILL RUN ({len(tests)} total)")
        print("="*70)
        
        for i, (env_type, test_name, make_args, desc) in enumerate(tests, 1):
            print(f"\n{i}. {test_name}")
            print(f"   Environment: {env_type}")
            print(f"   Description: {desc}")
            print(f"   Args: {make_args}")
        
        print("\n" + "="*70)
        print(f"Output directory: {self.results_dir}")
        print("="*70)
    
    def run_tests(self):
        """Run all tests"""
        tests = self.generate_tests()
        
        # Create results directory
        self.results_dir.mkdir(parents=True, exist_ok=True)
        
        print("\n" + "="*70)
        print(f"RUNNING {len(tests)} TESTS")
        print(f"Output: {self.results_dir}")
        print(f"Parallelism: {self.args.jobs} job(s)")
        print("="*70)
        
        # Run tests
        if self.args.jobs == 1:
            # Sequential
            for test in tests:
                result = self.run_single_test(test)
                self.results.append(result)
        else:
            # Parallel
            with Pool(self.args.jobs) as pool:
                self.results = pool.map(self.run_single_test, tests)
        
        # Save summary
        summary_file = self.results_dir / 'summary.json'
        with open(summary_file, 'w') as f:
            json.dump(self.results, f, indent=2)
        
        # Print summary
        self.print_summary()
    
    def print_summary(self):
        """Print test summary"""
        passed = sum(1 for r in self.results if r['passed'])
        total = len(self.results)
        
        print("\n" + "="*70)
        print("BENCHMARK SUMMARY")
        print("="*70)
        print(f"Total tests: {total}")
        print(f"Passed: {passed}/{total}")
        print(f"Failed: {total - passed}/{total}")
        print(f"\nResults: {self.results_dir}")
        print(f"Summary: {self.results_dir / 'summary.json'}")
        print("="*70)

def main():
    parser = argparse.ArgumentParser(description='AXI UVM Benchmark Runner')
    
    # Action (mutually exclusive)
    action = parser.add_mutually_exclusive_group(required=True)
    action.add_argument('--run', action='store_true', help='Run benchmarks')
    action.add_argument('--list', action='store_true', help='List tests that will run')
    
    # Test mode (mutually exclusive)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument('--no-regress', action='store_true', help='Single test (no regression)')
    mode.add_argument('--quick', action='store_true', help='Quick subset (no VCD, no graphics)')
    mode.add_argument('--full', action='store_true', help='Full regression suite (default)')
    
    # Environment selection
    env = parser.add_mutually_exclusive_group()
    env.add_argument('--mono-only', action='store_true', help='Run only monolithic tests')
    env.add_argument('--cosim-only', action='store_true', help='Run only co-simulation tests')
    
    # Test parameters
    parser.add_argument('--txn', type=int, default=5000, help='Number of transactions (default: 5000)')
    parser.add_argument('--txn-gap', type=int, default=0, help='Transaction gap in cycles (default: 0)')
    parser.add_argument('--test-type', default='axi_stress_test', help='Test name (default: axi_stress_test)')
    parser.add_argument('--uvm-verbosity', type=int, default=0, choices=[0,1,2,3], help='UVM verbosity (default: 0)')
    parser.add_argument('--test', help='Test log filename (for --no-regress only, e.g., my_test.log)')
    
    # Compile options
    parser.add_argument('--graphical', action='store_true', help='Enable graphical dashboard')
    parser.add_argument('--no-vcd', action='store_true', help='Disable VCD generation')
    parser.add_argument('--align-clocks', action='store_true', help='Align all clocks')
    parser.add_argument('--optimized-sync', action='store_true', help='Use optimized synchronizer (EXPERIMENTAL)')
    
    # Build control
    parser.add_argument('--force-rebuild', action='store_true', help='Force rebuild environments')
    parser.add_argument('--jobs', type=int, default=1, help='Number of parallel jobs (default: 1)')
    
    # Output
    parser.add_argument('--output-dir', help='Output directory name (default: uses timestamp for --run, not used for --list)')
    
    args = parser.parse_args()
    
    # Set default output_dir if not specified
    if not args.output_dir:
        if args.run:
            args.output_dir = datetime.now().strftime('%Y%m%d_%H%M%S')
        else:
            args.output_dir = 'list_only'  # Dummy value for list mode
    
    # Default to full if no mode specified
    if not args.no_regress and not args.quick and not args.full:
        args.full = True
    
    # Create runner
    runner = BenchmarkRunner(args)
    
    # List or run
    if args.list:
        runner.list_tests()
    else:
        # Setup environments
        runner.setup_environments()
        
        # Run tests
        runner.run_tests()

if __name__ == '__main__':
    main()
