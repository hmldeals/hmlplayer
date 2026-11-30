# Launch HML Player from the build folder (uses MSYS2 DLLs until we make a deploy package).
param([string]$File)
$env:PATH = "C:\msys64\ucrt64\bin;$env:PATH"
$exe = Join-Path $PSScriptRoot "build\HMLPlayer.exe"
if ($File) { Start-Process $exe -ArgumentList "`"$File`"" } else { Start-Process $exe }
