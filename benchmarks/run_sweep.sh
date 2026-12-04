#!/usr/bin/env bash
set -euo pipefail
study=$(realpath "$(dirname "$0")")
repository=$(realpath "${1:?Pass the Git checkout containing the three cores}")
shift
if [ "$#" -eq 0 ]; then
  set -- cordic_iterative:{170,175,190,200,210,215,220} \
    cordic_unrolled_reg:{26,27} cordic_pipelined:{180,190,205,215,220}
fi
output_root=$(realpath -m "${CORDIC_OUTPUT_DIR:-$repository/build/cordic-benchmark}")

for target in "$@"; do
  if [[ ! "$target" =~ ^(cordic_iterative|cordic_unrolled_reg|cordic_pipelined):([1-9][0-9]*)$ ]]; then
    printf 'Invalid target %s. Expected CORE:MHZ with an integer frequency.\n' "$target" >&2
    exit 2
  fi
  core=${BASH_REMATCH[1]}
  frequency=${BASH_REMATCH[2]}
  output="$output_root/clock-sweep/$core/${frequency}MHz"
  mkdir -p "$output"
  awk -v mhz="$frequency" '/^create_clock / {$0 = sprintf("create_clock -name cordic_clk -period %.9f [get_ports clk]", 1000 / mhz)} {print}' \
    "$study/benchmark.xdc" > "$output/clock.xdc"
  if (cd "$output" && vivado -mode batch -source "$study/build_core.tcl" \
       -log vivado.log -journal vivado.jou -tclargs "$repository" "$core" "$output" "$output/clock.xdc" > console.log 2>&1); then
    printf '%s %s MHz\n' "$core" "$frequency"
    cat "$output/register-slack.tsv"
  else
    tail -40 "$output/console.log" >&2
    exit 1
  fi
done
