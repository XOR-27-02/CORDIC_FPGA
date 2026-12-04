"""Collect routed benchmark results and RTL cycle counts."""

import argparse
import csv
import re
from pathlib import Path


STUDY = Path(__file__).resolve().parent
CORES = {
    "Iterative": "cordic_iterative",
    "Unrolled": "cordic_unrolled_reg",
    "Pipelined": "cordic_pipelined",
}
FIELDS = (
    "core", "frequency_mhz", "period_ns", "register_setup_ns", "register_hold_ns",
    "all_paths_setup_ns", "all_paths_hold_ns", "register_timing_pass",
    "luts", "flip_flops", "dsps", "latency_cycles", "input_interval_cycles",
    "latency_ns", "million_angles_per_second", "evidence_directory",
)


def read_slack(path, core):
    with path.open(newline="") as source:
        row, = csv.DictReader(source, delimiter="\t")
    if row["core"] != core:
        raise ValueError(f"Unexpected core in {path}")
    return float(row["setup_ns"]), float(row["hold_ns"])


def resource_counts(run):
    utilization = (run / "utilization.rpt").read_text()
    return [
        int(re.search(rf"^\|\s*{resource}\s*\|\s*(\d+)", utilization, re.MULTILINE)[1])
        for resource in ("Slice LUTs", "Register as Flip Flop", "DSPs")
    ]


def read_point(run, core, frequency, constraint_path, baseline_constraints):
    constraints = constraint_path.read_text().splitlines()
    constraint_period = float(re.search(r"-period (\S+)", constraints[0])[1])
    if abs(constraint_period - 1000 / frequency) > 1e-8 or constraints[1:] != baseline_constraints:
        raise ValueError(f"Unexpected clock or boundary constraints in {run}")
    timing = (run / "timing.rpt").read_text()
    clock = re.search(r"^cordic_clk\s+\{[^}]+\}\s+(\S+)", timing, re.MULTILINE)
    if not clock or abs(float(clock[1]) - constraint_period) > 0.001:
        raise ValueError(f"Routed timing report has the wrong clock in {run}")
    route_status = (run / "route-status.rpt").read_text()
    if not re.search(r"nets with routing errors\.*\s*:\s*0\s*:", route_status):
        raise ValueError(f"Routing errors in {run}")
    setup, hold = read_slack(run / "register-slack.tsv", core)
    all_setup, all_hold = read_slack(run / "slack.tsv", core)
    return setup, hold, all_setup, all_hold, resource_counts(run)


def read_cycles(log):
    text = log.read_text()
    if not re.search(r"^  PASS$", text, re.MULTILINE):
        raise ValueError(f"Missing simulation PASS in {log}")
    latency = re.search(r"seen (\d+)\.\.\1, want \1", text)
    interval = re.search(r"65535 gaps, (\d+)\.\.\1 cycles", text)
    if not latency or not interval:
        raise ValueError(f"Missing constant latency or input interval in {log}")
    return int(latency[1]), int(interval[1])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("run_directory", type=Path)
    root = parser.parse_args().run_directory.resolve()
    common_xdc = STUDY / "benchmark.xdc"
    baseline_constraints = common_xdc.read_text().splitlines()[1:]
    rows = []
    for label, core in CORES.items():
        runs = root / "clock-sweep" / core
        latency, interval = read_cycles(root / "simulation" / f"{core}-it16.log")
        paths = {100: root / core}
        paths.update({int(run.name.removesuffix("MHz")): run for run in runs.glob("*MHz")})
        for frequency, run in sorted(paths.items()):
            constraint_path = common_xdc if run == root / core else run / "clock.xdc"
            setup, hold, all_setup, all_hold, counts = read_point(
                run, core, frequency, constraint_path, baseline_constraints
            )
            period = 1000 / frequency
            passes = setup >= 0 and hold >= 0
            rows.append([
                label, frequency, f"{period:.6f}", setup, hold, all_setup, all_hold,
                "pass" if passes else "fail", *counts, latency, interval,
                f"{period * latency:.6f}" if passes else "",
                f"{frequency / interval:.6f}" if passes else "",
                run.relative_to(root),
            ])
    with (root / "results.csv").open("w", newline="") as output:
        writer = csv.writer(output, lineterminator="\n")
        writer.writerow(FIELDS)
        writer.writerows(rows)


if __name__ == "__main__":
    main()
