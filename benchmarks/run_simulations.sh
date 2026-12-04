#!/usr/bin/env bash
set -euo pipefail
repository=$(realpath "${1:?Pass the Git checkout containing the three cores}")
output=$(realpath -m "${CORDIC_OUTPUT_DIR:-$repository/build/cordic-benchmark}")/simulation
mkdir -p "$output"
cd "$repository"

PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover -s tests
for count in 1 8 16; do
  vectors="$output/cordic_iter$count.mem"
  PYTHONDONTWRITEBYTECODE=1 python3 -m model.cordic --iterations "$count" --vectors "$vectors"
  if [ "$count" -eq 16 ]; then
    cmp "$vectors" tests/vectors/cordic_iter16.mem
  fi
  for core in cordic_iterative cordic_unrolled_reg cordic_pipelined; do
    latency=$((count + 1))
    if [ "$core" = cordic_unrolled_reg ]; then latency=1; fi
    result="$output/$core-it$count"
    iverilog -g2005 -Wall -Wno-timescale -I rtl -s tb_cordic_core -D"DUT=$core" \
      -P"tb_cordic_core.ITER=$count" -P"tb_cordic_core.LAT=$latency" \
      -o "$result.vvp" tb/tb_cordic_core.v rtl/*.v
    vvp -n "$result.vvp" "+VECTORS=$vectors" | tee "$result.log"
    grep -q '^  PASS$' "$result.log"
  done
done

iverilog -g2005 -Wall -Wno-timescale -I rtl -s tb_cordic_nexys4 \
  -Ptb_cordic_nexys4.UART_BIT_CYCLES=868 -o "$output/nexys4.vvp" tb/tb_cordic_nexys4.v rtl/*.v
vvp -n "$output/nexys4.vvp" | tee "$output/nexys4.log"
grep -q '^PASS:' "$output/nexys4.log"
