#!/usr/bin/env python3
"""
Benchmark Analysis and Report Generation
Analyzes all benchmark results and generates comprehensive reports with graphs

Usage:
  python3 scripts/analyze.py [timestamp]
  
  If timestamp not provided, analyzes the latest benchmark run
"""

import os
import sys
import json
import matplotlib
matplotlib.use('Agg')  # Non-interactive backend
import matplotlib.pyplot as plt
import numpy as np
from pathlib import Path
from datetime import datetime

BASE_DIR = Path(__file__).parent.parent
BENCHMARK_DIR = BASE_DIR / "benchmark_results"

class BenchmarkAnalyzer:
    def __init__(self, timestamp=None):
        if timestamp:
            self.results_dir = BENCHMARK_DIR / timestamp
        else:
            # Find latest
            dirs = sorted([d for d in BENCHMARK_DIR.iterdir() if d.is_dir()], reverse=True)
            if not dirs:
                print("No benchmark results found!")
                sys.exit(1)
            self.results_dir = dirs[0]
            
        print(f"Analyzing benchmarks from: {self.results_dir}")
        
        # Load results
        summary_file = self.results_dir / 'summary.json'
        if not summary_file.exists():
            print(f"Error: No summary.json found in {self.results_dir}")
            sys.exit(1)
            
        with open(summary_file) as f:
            self.results = json.load(f)
            
        # Load config
        with open(self.results_dir / 'config.json') as f:
            self.config = json.load(f)
            
    def calculate_metrics(self):
        """Calculate performance metrics"""
        for r in self.results:
            if r['passed'] and r['sim_time_ns'] and r['wall_time_s']:
                # Effective frequency (CLK0 at 100MHz = 10ns period)
                clk0_period_ns = 10
                clk0_cycles = r['sim_time_ns'] / clk0_period_ns
                r['clk0_freq_hz'] = clk0_cycles / r['wall_time_s']
                r['clk0_freq_khz'] = r['clk0_freq_hz'] / 1000
                
                # Simulation speed (ns/s)
                r['sim_speed_ns_per_s'] = r['sim_time_ns'] / r['wall_time_s']
            else:
                r['clk0_freq_hz'] = 0
                r['clk0_freq_khz'] = 0
                r['sim_speed_ns_per_s'] = 0
                
    def generate_comparison_chart(self):
        """Generate mono vs cosim comparison chart"""
        mono_results = [r for r in self.results if 'mono' in r['name'] and r['passed']]
        cosim_results = [r for r in self.results if 'cosim' in r['name'] and r['passed']]
        
        if not mono_results or not cosim_results:
            print("Insufficient data for comparison chart")
            return
            
        # Group by experiment type
        experiments = {}
        for r in mono_results:
            exp_type = r['name'].replace('mono_', '')
            if exp_type not in experiments:
                experiments[exp_type] = {'mono': None, 'cosim': None}
            experiments[exp_type]['mono'] = r
            
        for r in cosim_results:
            exp_type = r['name'].replace('cosim_', '')
            if exp_type in experiments:
                experiments[exp_type]['cosim'] = r
                
        # Filter complete pairs
        complete_exps = {k: v for k, v in experiments.items() 
                        if v['mono'] and v['cosim']}
        
        if not complete_exps:
            print("No matching mono/cosim experiment pairs found")
            return
            
        # Create comparison chart
        fig, (ax1, ax2) = plt.subplots(1, 2, figsize=(14, 6))
        
        exp_names = list(complete_exps.keys())
        x = np.arange(len(exp_names))
        width = 0.35
        
        # Chart 1: Effective Clock Frequency
        mono_freqs = [complete_exps[e]['mono']['clk0_freq_khz'] for e in exp_names]
        cosim_freqs = [complete_exps[e]['cosim']['clk0_freq_khz'] for e in exp_names]
        
        ax1.bar(x - width/2, mono_freqs, width, label='Monolithic', color='steelblue')
        ax1.bar(x + width/2, cosim_freqs, width, label='Co-simulation', color='coral')
        ax1.set_ylabel('Effective CLK0 Frequency (kHz)')
        ax1.set_title('Performance Comparison: Mono vs Cosim')
        ax1.set_xticks(x)
        ax1.set_xticklabels(exp_names, rotation=45, ha='right')
        ax1.legend()
        ax1.grid(True, alpha=0.3)
        
        # Chart 2: Wall Time
        mono_times = [complete_exps[e]['mono']['wall_time_s'] for e in exp_names]
        cosim_times = [complete_exps[e]['cosim']['wall_time_s'] for e in exp_names]
        
        ax2.bar(x - width/2, mono_times, width, label='Monolithic', color='steelblue')
        ax2.bar(x + width/2, cosim_times, width, label='Co-simulation', color='coral')
        ax2.set_ylabel('Wall Clock Time (seconds)')
        ax2.set_title('Execution Time Comparison')
        ax2.set_xticks(x)
        ax2.set_xticklabels(exp_names, rotation=45, ha='right')
        ax2.legend()
        ax2.grid(True, alpha=0.3)
        
        plt.tight_layout()
        chart_file = self.results_dir / 'comparison_chart.png'
        plt.savefig(chart_file, dpi=300, bbox_inches='tight')
        print(f"Generated: {chart_file}")
        plt.close()
        
    def generate_overhead_chart(self):
        """Generate overhead analysis chart (VCD, Graphics, etc.)"""
        # Find baseline and variant experiments
        mono_baseline = next((r for r in self.results 
                             if r['name'] == 'mono_baseline' and r['passed']), None)
        cosim_baseline = next((r for r in self.results 
                              if r['name'] == 'cosim_baseline' and r['passed']), None)
        
        if not mono_baseline or not cosim_baseline:
            print("Missing baseline experiments for overhead analysis")
            return
            
        fig, ax = plt.subplots(figsize=(10, 6))
        
        # Mono overheads
        mono_exps = ['baseline', 'graphical', 'vcd', 'gap1000', 'aligned']
        mono_overheads = []
        mono_labels = []
        
        for exp in mono_exps:
            r = next((x for x in self.results if x['name'] == f'mono_{exp}' and x['passed']), None)
            if r:
                overhead = ((r['wall_time_s'] / mono_baseline['wall_time_s']) - 1) * 100
                mono_overheads.append(overhead)
                mono_labels.append(exp)
                
        # Cosim overheads
        cosim_exps = ['baseline', 'graphical', 'vcd', 'gap1000', 'lockstep', 'aligned']
        cosim_overheads = []
        cosim_labels = []
        
        for exp in cosim_exps:
            r = next((x for x in self.results if x['name'] == f'cosim_{exp}' and x['passed']), None)
            if r:
                overhead = ((r['wall_time_s'] / cosim_baseline['wall_time_s']) - 1) * 100
                cosim_overheads.append(overhead)
                cosim_labels.append(exp)
                
        # Plot
        x_mono = np.arange(len(mono_labels))
        x_cosim = np.arange(len(cosim_labels))
        
        ax.bar(x_mono - 0.2, mono_overheads, 0.4, label='Monolithic', color='steelblue')
        ax.bar(x_cosim + 0.2, cosim_overheads, 0.4, label='Co-simulation', color='coral')
        
        ax.set_ylabel('Overhead (%)')
        ax.set_title('Performance Overhead Analysis')
        ax.set_xticks(np.arange(max(len(mono_labels), len(cosim_labels))))
        ax.set_xticklabels(mono_labels if len(mono_labels) >= len(cosim_labels) else cosim_labels, 
                          rotation=45, ha='right')
        ax.axhline(y=0, color='black', linestyle='-', linewidth=0.8)
        ax.legend()
        ax.grid(True, alpha=0.3)
        
        plt.tight_layout()
        chart_file = self.results_dir / 'overhead_analysis.png'
        plt.savefig(chart_file, dpi=300, bbox_inches='tight')
        print(f"Generated: {chart_file}")
        plt.close()
        
    def generate_report(self):
        """Generate text report"""
        report_file = self.results_dir / 'ANALYSIS_REPORT.txt'
        
        with open(report_file, 'w') as f:
            f.write("="*70 + "\n")
            f.write("BENCHMARK ANALYSIS REPORT\n")
            f.write("="*70 + "\n\n")
            
            f.write(f"Timestamp: {self.config['timestamp']}\n")
            f.write(f"Transaction Count: {self.config['txn_count']}\n")
            f.write(f"Mode: {self.config['mode']}\n")
            f.write(f"Quick Mode: {self.config['quick']}\n\n")
            
            f.write("="*70 + "\n")
            f.write("DETAILED RESULTS\n")
            f.write("="*70 + "\n\n")
            
            for r in self.results:
                f.write(f"Experiment: {r['name']}\n")
                f.write(f"  Description: {r['description']}\n")
                f.write(f"  Status: {'✅ PASSED' if r['passed'] else '❌ FAILED'}\n")
                if r['passed']:
                    f.write(f"  Wall Time: {r['wall_time_s']:.2f}s\n")
                    f.write(f"  Sim Time: {r['sim_time_ns']} ns\n")
                    f.write(f"  CLK0 Freq: {r['clk0_freq_khz']:.2f} kHz\n")
                    f.write(f"  Sim Speed: {r['sim_speed_ns_per_s']:.0f} ns/s\n")
                f.write("\n")
                
            # Summary statistics
            f.write("="*70 + "\n")
            f.write("SUMMARY STATISTICS\n")
            f.write("="*70 + "\n\n")
            
            passed_results = [r for r in self.results if r['passed']]
            if passed_results:
                freqs = [r['clk0_freq_khz'] for r in passed_results]
                f.write(f"Average CLK0 Frequency: {np.mean(freqs):.2f} kHz\n")
                f.write(f"Min CLK0 Frequency: {np.min(freqs):.2f} kHz\n")
                f.write(f"Max CLK0 Frequency: {np.max(freqs):.2f} kHz\n\n")
                
                times = [r['wall_time_s'] for r in passed_results]
                f.write(f"Average Wall Time: {np.mean(times):.2f}s\n")
                f.write(f"Min Wall Time: {np.min(times):.2f}s\n")
                f.write(f"Max Wall Time: {np.max(times):.2f}s\n\n")
                
            # Goals achievement
            f.write("="*70 + "\n")
            f.write("GOALS ACHIEVEMENT\n")
            f.write("="*70 + "\n\n")
            
            f.write("Target: 10+ kHz for 4 async clocks\n")
            f.write("Target: 25+ kHz for single clock\n\n")
            
            if passed_results:
                avg_freq = np.mean([r['clk0_freq_khz'] for r in passed_results])
                if avg_freq >= 10:
                    f.write(f"✅ GOAL ACHIEVED: {avg_freq:.2f} kHz average\n")
                else:
                    f.write(f"❌ GOAL NOT MET: {avg_freq:.2f} kHz average\n")
                    
        print(f"Generated: {report_file}")
        
    def export_for_pdf(self):
        """Export analysis data in format suitable for PDF generation"""
        export_file = self.results_dir / 'analysis.json'
        
        passed_results = [r for r in self.results if r['passed']]
        
        # Calculate key findings
        findings = []
        if passed_results:
            freqs = [r['clk0_freq_khz'] for r in passed_results]
            avg_freq = np.mean(freqs)
            
            findings.append(f"Average CLK0 frequency: {avg_freq:.2f} KHz")
            
            # Find mono baseline
            mono_base = next((r for r in passed_results if r['name'] == 'mono_baseline'), None)
            cosim_base = next((r for r in passed_results if r['name'] == 'cosim_baseline'), None)
            
            if mono_base and cosim_base:
                overhead = ((cosim_base['wall_time_s'] - mono_base['wall_time_s']) / mono_base['wall_time_s']) * 100
                findings.append(f"Co-simulation overhead: {overhead:.1f}%")
                
            # VCD overhead
            mono_base = next((r for r in passed_results if r['name'] == 'mono_baseline'), None)
            mono_vcd = next((r for r in passed_results if r['name'] == 'mono_vcd'), None)
            if mono_base and mono_vcd:
                vcd_overhead = ((mono_vcd['wall_time_s'] - mono_base['wall_time_s']) / mono_base['wall_time_s']) * 100
                findings.append(f"VCD dump overhead: {vcd_overhead:.1f}%")
                
            # Graphics overhead
            mono_base = next((r for r in passed_results if r['name'] == 'mono_baseline'), None)
            mono_graph = next((r for r in passed_results if r['name'] == 'mono_graphical'), None)
            if mono_base and mono_graph:
                graph_overhead = ((mono_graph['wall_time_s'] - mono_base['wall_time_s']) / mono_base['wall_time_s']) * 100
                findings.append(f"Graphical display overhead: {graph_overhead:.1f}%")
                
            # Goal achievement
            if avg_freq >= 10:
                findings.append(f"✅ Goal achieved: {avg_freq:.2f} KHz > 10 KHz target")
            else:
                findings.append(f"Goal not met: {avg_freq:.2f} KHz < 10 KHz target")
        
        export_data = {
            'config': self.config,
            'summary': passed_results,
            'findings': findings,
            'analysis': f"Comprehensive benchmark analysis completed on {datetime.now().strftime('%Y-%m-%d %H:%M:%S')}.\nTotal experiments: {len(self.results)}, Passed: {len(passed_results)}."
        }
        
        with open(export_file, 'w') as f:
            json.dump(export_data, f, indent=2)
            
        print(f"Generated: {export_file}")
        return export_file
    
    def run_analysis(self):
        """Run complete analysis"""
        print("\nCalculating metrics...")
        self.calculate_metrics()
        
        print("Generating comparison chart...")
        self.generate_comparison_chart()
        
        print("Generating overhead analysis...")
        self.generate_overhead_chart()
        
        print("Generating report...")
        self.generate_report()
        
        print("Exporting data for PDF...")
        pdf_file = self.export_for_pdf()
        
        print(f"\n{'='*70}")
        print("ANALYSIS COMPLETE")
        print(f"{'='*70}")
        print(f"Results directory: {self.results_dir}")
        print("\nGenerated files:")
        print("  - ANALYSIS_REPORT.txt")
        print("  - comparison_chart.png")
        print("  - overhead_analysis.png")
        print("  - analysis.json (for PDF updates)")
        print(f"\nTo update PDF:")
        print(f"  python3 scripts/update_pdf_benchmarks.py {pdf_file}")
        
def main():
    timestamp = sys.argv[1] if len(sys.argv) > 1 else None
    
    analyzer = BenchmarkAnalyzer(timestamp)
    analyzer.run_analysis()
    
if __name__ == '__main__':
    main()
