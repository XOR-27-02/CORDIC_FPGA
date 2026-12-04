---
title: "CORDIC Core Comparison"
author: "CORDIC FPGA project"
date: "4 December 2026"
---

## Abstract

The iterative, registered unrolled and pipelined CORDIC cores matched the same golden outputs for all 65,536 angle codes at 16 iterations. Their highest tested passing internal clocks were 215, 26 and 215 MHz, respectively. The pipelined core had the highest sustained input rate.

## 1. Functional verification

The shared Icarus Verilog 12.0 scoreboard checked all angle codes, 20,000 seeded random inputs, boundary cases and reset at 1, 8 and 16 iterations. All three cores matched the model bit for bit. At 16 iterations, each accepted 85,580 inputs and reset discarded the transactions still in flight. Over all 65,536 angle codes, the 16-iteration integer model's largest absolute error against floating point was 1.292 output LSB for each function.

Latency runs from input acceptance to assertion of `out_valid`. The input interval was measured over all 65,535 consecutive acceptances during continuous input.

## 2. Post-route comparison

Vivado 2026.1 built each full-circle core out of context for `xc7a100tcsg324-1` at `ITERATIONS=16`. Each build used the same 10.000 ns clock, clock-source model, zero I/O delays and default directives. Resource counts exclude the board wrapper. The slack columns measure register-to-register paths.

Table 1. Routed resources and slack, with cycle counts from RTL simulation.

| Core | LUTs | Flip-flops | DSPs | Setup WNS (ns) | Hold WHS (ns) | Latency (cycles) | Input interval (cycles) |
|:---|---:|---:|---:|---:|---:|---:|---:|
| Iterative | 208 | 101 | 0 | +4.191 | +0.213 | 17 | 17 |
| Unrolled | 881 | 50 | 0 | -27.264 | +0.403 | 1 | 1 |
| Pipelined | 898 | 900 | 0 | +4.593 | +0.163 | 17 | 1 |

At 100 MHz the pipelined core accepts 100 million angles/s, versus 5.88 million for the iterative core. Both return the first result after 170 ns. The unrolled datapath completes a result after one simulated cycle, but its critical path crosses 76 logic levels and misses the 10 ns target.

Vivado also reported input-to-register hold violations for all three runs. The worst boundary-inclusive hold slack was -0.994 ns (iterative), -1.179 ns (unrolled), -1.178 ns (pipelined). External timing depends on the surrounding logic and pin placement.

<div style="break-before: page;"></div>

## 3. Clock-frequency sweep

Each target was synthesized, placed and routed independently. Only the clock period changed. A point passes when both register-to-register setup and hold slack are nonnegative. The next higher failing test point brackets each result on the tested grid. Individual routing runs can produce different slack at a given clock. These results characterize the internal core paths under the out-of-context model.

Table 2. Highest passing target, next tested failure, and performance calculated from the measured cycle counts.

| Core | Passing clock (MHz) | Setup slack (ns) | Hold slack (ns) | Next failed (MHz) | Latency (ns) | Million angles/s |
|:---|---:|---:|---:|---:|---:|---:|
| Iterative | 215 | +0.009 | +0.227 | 220 | 79.07 | 12.65 |
| Unrolled | 26 | +0.032 | +0.403 | 27 | 38.46 | 26.00 |
| Pipelined | 215 | +0.031 | +0.073 | 220 | 79.07 | 215.00 |

Latency is the cycle count times the clock period. Sustained input rate is the clock frequency divided by cycles between accepted inputs. The limiting passes had 9–32 ps of setup slack. All three still showed I/O-boundary hold violations in the out-of-context model. The [sweep CSV](../benchmarks/results/clock-sweep.csv) records the individual targets, resource counts and I/O-inclusive slack.

## 4. Reproduction

The RTL is from GitHub `main` at `f1fd8a7`. The tracked `cordic_iter16.mem` matched the regenerated Python vectors byte for byte. The [README](../README.md) gives the simulation, Vivado build, sweep and CSV commands. Runners use the same [clock context](../benchmarks/benchmark.xdc) and keep new runs in `build/cordic-benchmark`. The clock context follows the [AMD Hierarchical Design User Guide](https://docs.amd.com/r/en-US/ug905-vivado-hierarchical-design/Out-of-Context-Design-Constraints).

The [100 MHz results](../benchmarks/results/100mhz.csv) and [evidence archive](../benchmarks/results/evidence.zip) preserve the original routed results. The archive includes timing, utilization and routing reports, the per-target constraints and the nine shared-core simulation logs.
