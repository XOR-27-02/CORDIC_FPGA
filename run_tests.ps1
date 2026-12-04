# run_tests.ps1
# Runs the model's unit tests, builds the shared vectors, then runs every
# CORDIC testbench with Icarus Verilog.
# Run from anywhere:  powershell -ExecutionPolicy Bypass -File cordic\run_tests.ps1
# Set $env:CORDIC_PYTHON to your Python if Vivado's is not at the path below.
#
# Author: Said

$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot

$py = $env:CORDIC_PYTHON
if (-not $py) { $py = "C:\AMDDesignTools\2026.1.1\tps\win64\python-3.13.0\python.exe" }

# Reference model: unit tests, then vectors at 1, 8 and 16 iterations
& $py -m unittest discover -s tests
New-Item -ItemType Directory -Force tests\vectors, build | Out-Null
foreach ($n in 1, 8, 16) {
    & $py -m model.cordic --iterations $n --vectors "tests\vectors\cordic_iter$n.mem"
}

$rtl = "rtl\cordic_stage.v", "rtl\cordic_unrolled.v", "rtl\cordic_angle_reduce.v",
       "rtl\cordic_output_restore.v", "rtl\cordic_unrolled_reg.v",
       "rtl\cordic_pipelined.v", "rtl\cordic_iterative.v"

# Datapath-only testbenches (reduced angles)
iverilog -I rtl -o build\stage.vvp tb\tb_cordic_stage.v rtl\cordic_stage.v
vvp -n build\stage.vvp
iverilog -I rtl -o build\unrolled.vvp tb\tb_cordic_unrolled.v @rtl
vvp -n build\unrolled.vvp

# Ishak's testbench for the iterative core
iverilog -I rtl -o build\iterative_own.vvp tb\tb_cordic_iterative.v @rtl
vvp -n build\iterative_own.vvp

# Shared testbench on all three full-circle cores: name, latency at ITERATIONS = n
$cores = @(
    @{ Name = "cordic_iterative";    Lat = { param($n) $n + 1 } },
    @{ Name = "cordic_unrolled_reg"; Lat = { param($n) 1 } },
    @{ Name = "cordic_pipelined";    Lat = { param($n) $n + 1 } }
)
foreach ($core in $cores) {
    foreach ($n in 1, 8, 16) {
        $lat = & $core.Lat $n
        $out = "build\$($core.Name)_it$n.vvp"
        iverilog -I rtl "-DDUT=$($core.Name)" "-Ptb_cordic_core.ITER=$n" "-Ptb_cordic_core.LAT=$lat" -o $out tb\tb_cordic_core.v @rtl
        Write-Host "== $($core.Name), ITERATIONS=$n"
        vvp -n $out "+VECTORS=tests\vectors\cordic_iter$n.mem"
    }
}
