#!/usr/bin/env bash
set -uo pipefail
study=$(realpath "$(dirname "$0")")
repository=$(realpath "${1:?Pass the Git checkout containing the three cores}")
shift
if [ "$#" -eq 0 ]; then
  set -- cordic_iterative cordic_unrolled_reg cordic_pipelined
fi
output_root=$(realpath -m "${CORDIC_OUTPUT_DIR:-$repository/build/cordic-benchmark}")
status=0
for core in "$@"; do
  output="$output_root/$core"
  mkdir -p "$output"
  if (cd "$output" && vivado -mode batch -source "$study/build_core.tcl" \
       -log vivado.log -journal vivado.jou -tclargs "$repository" "$core" "$output" > console.log 2>&1); then
    cat "$output/slack.tsv"
  else
    tail -35 "$output/console.log"
    status=1
  fi
done
exit "$status"
