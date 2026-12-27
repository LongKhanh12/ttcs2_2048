param(
    [string]$IcarusBin = '',
    [string]$IcarusLib = '',
    [string]$BuildDir = ''
)
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
if (!$BuildDir) { $BuildDir = Join-Path $projectRoot 'build/sim' }
New-Item -ItemType Directory -Force -Path $BuildDir | Out-Null
$BuildDir = (Resolve-Path -LiteralPath $BuildDir).Path
$compiler = if ($IcarusBin) { Join-Path $IcarusBin 'iverilog.exe' } else { 'iverilog' }
$runtime = if ($IcarusBin) { Join-Path $IcarusBin 'vvp.exe' } else { 'vvp' }
$sources = @(Get-ChildItem (Join-Path $projectRoot 'rtl/*.v') | ForEach-Object FullName)
foreach ($test in @('tb_move_2048','tb_game_2048','tb_vga_timing','tb_renderer_2048','tb_top')) {
    $binary = Join-Path $BuildDir "$test.vvp"
    $compileArgs = @('-g2012','-Wall','-DSIMULATION','-s',$test,'-o',$binary)
    if ($IcarusLib) { $compileArgs += @('-B',$IcarusLib) }
    $compileArgs += $sources
    $compileArgs += Join-Path $projectRoot "sim/$test.v"
    & $compiler @compileArgs
    if ($LASTEXITCODE -ne 0) { throw "Compile failed: $test" }
    $runArgs = @()
    if ($IcarusLib) { $runArgs += @('-M','-','-M',$IcarusLib) }
    $runArgs += $binary
    & $runtime @runArgs
    if ($LASTEXITCODE -ne 0) { throw "Simulation failed: $test" }
}
Write-Host 'All five simulation suites passed.'
