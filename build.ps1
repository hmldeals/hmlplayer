# Build HML Player with the MSYS2 UCRT64 toolchain.
# Not "Stop": PowerShell 5.1 treats any stderr output (e.g. CMake warnings) as a fatal error.
$ErrorActionPreference = "Continue"
$env:PATH = "C:\msys64\ucrt64\bin;$env:PATH"
Set-Location $PSScriptRoot

cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
cmake --build build
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host "`nBuilt: $PSScriptRoot\build\HMLPlayer.exe"
