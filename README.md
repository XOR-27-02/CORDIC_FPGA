# CORDIC FPGA

Three Verilog architectures for full-circle sine and cosine on the Digilent Nexys 4 Artix-7. All three use the same 16-bit angle code and return signed 16-bit outputs scaled by `2^14`. The iteration count is configurable at synthesis time and defaults to 16.

## Results

All three cores matched the shared golden vectors at 1, 8 and 16 iterations. The clock sweep used the `xc7a100tcsg324-1` part in Vivado 2026.1 with 16 iterations.

| Core | Highest tested internal clock | Latency at that clock | Sustained rate |
|:---|---:|---:|---:|
| Iterative | 215 MHz | 79.07 ns | 12.65 million pairs/s |
| Registered unrolled | 26 MHz | 38.46 ns | 26 million pairs/s |
| Pipelined | 215 MHz | 79.07 ns | 215 million pairs/s |

The sweep measures register-to-register timing with each core built separately. The board demo uses the iterative core at 100 MHz. The unrolled core missed the 100 MHz setup target.

[Comparison report (PDF)](docs/cordic-core-comparison.pdf) · [Report source](docs/cordic-core-comparison.md) · [100 MHz results](benchmarks/results/100mhz.csv) · [Clock sweep](benchmarks/results/clock-sweep.csv) · [Raw reports and simulation logs](benchmarks/results/evidence.zip)

## Run the Nexys 4 demo

<p align="center">
  <img src="docs/images/board-uart-47_8deg.jpg" width="44%" alt="Nexys 4 showing sine 0.74 and cosine 0.67 after 47.8 degrees was sent from the browser panel">
  <img src="docs/images/board-135deg.jpg" width="54%" alt="Nexys 4 showing sine 0.71 and cosine -0.71">
</p>

Left: 47.8° sent from the browser panel over USB-UART; the display shows sine 0.74 and cosine 0.67 (Center mode). Right: an angle near 135°, sine 0.71 and cosine −0.71.

With Vivado 2026.1 on your path, build from the repository root:

```bash
mkdir -p build/nexys4
(cd build/nexys4 && vivado -mode batch -source ../../scripts/build_nexys4.tcl -tclargs .)
```

Connect and power on the Nexys 4. In **Vivado Hardware Manager**, open the Digilent target and program the `xc7a100t` with `build/nexys4/cordic_nexys4.bit`. On Linux, open the browser panel from the repository root:

```bash
python3 scripts/angle_ui.py
```

Enter a signed angle in degrees and press **Enter**. The panel finds the Digilent USB-UART port automatically. To select a port manually, pass its device path as an argument. The Linux terminal sender is available as `python3 scripts/send_angle.py /dev/ttyUSB0` with your actual device path.

| Button | Action |
|:---|:---|
| Left | Sine with six decimal places |
| Center | Sine on the left, cosine on the right, two decimal places each |
| Right | Cosine with six decimal places |
| Down | Compute the angle encoded by the 16 switches |
| Up | Clear the display and return to Main mode |

## Reproduce the comparison

On Linux, use Python 3.9 or later, Bash, Icarus Verilog and Vivado 2026.1. Run these commands from the repository root:

```bash
bash benchmarks/run_simulations.sh .
bash benchmarks/run_builds.sh .
bash benchmarks/run_sweep.sh .
python3 benchmarks/summarize_sweep.py build/cordic-benchmark
```

The Vivado runners default to all published targets. To rerun a single sweep point, use `bash benchmarks/run_sweep.sh . cordic_pipelined:215`. Logs, reports and the regenerated CSV go under `build/cordic-benchmark`. Set `CORDIC_OUTPUT_DIR` to use a different directory and pass that same directory to the CSV collector. Windows users can run the model and shared core tests with [`run_tests.ps1`](run_tests.ps1).

## Authors

- **Ishaq Kolla** ([@Ishaq-ML](https://github.com/Ishaq-ML)): iterative core, angle reduction and output restore, Python reference model and its tests, Nexys 4 demo (UART input, decimal display, angle panel), Vivado benchmark and comparison report.
- **Said** ([@XOR-27-02](https://github.com/XOR-27-02)): micro-rotation stage, unrolled and registered unrolled cores, pipelined core, shared core testbench and the Windows test runner.

Parts of the code were written with AI assistance.

## License

[MIT](LICENSE)
