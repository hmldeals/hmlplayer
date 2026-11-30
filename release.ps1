# Build the lean HML Player (static Qt + self-contained libmpv) into
# dist\HMLPlayer and create dist\HMLPlayer-Setup-<version>.exe.
#
# One-time setup (MSYS2 UCRT64, see README): build the lean dependencies with
#   tools/lean/build-ffmpeg.sh, build-libplacebo.sh, build-mpv.sh, build-qt.sh
# They install into C:\msys64\opt\hml-deps and only need rebuilding when
# upgrading FFmpeg/mpv/Qt.
$ErrorActionPreference = "Continue"
Set-Location $PSScriptRoot

$env:MSYSTEM = "UCRT64"; $env:CHERE_INVOKING = "1"
$script = ($PSScriptRoot -replace '\\', '/') + "/tools/lean/build-app.sh"
& C:\msys64\usr\bin\bash.exe -lc "bash '$script'"
if ($LASTEXITCODE -ne 0) { Write-Host "Lean build failed"; exit 1 }

$env:PATH = "C:\msys64\ucrt64\bin;$env:PATH"
Push-Location "$PSScriptRoot\installer"
makensis -V2 hmlplayer.nsi
$code = $LASTEXITCODE
Pop-Location
if ($code -ne 0) { Write-Host "Installer build failed"; exit 1 }

Get-ChildItem "$PSScriptRoot\dist\HMLPlayer-Setup-*.exe" | ForEach-Object { "Installer: $($_.FullName) ($([math]::Round($_.Length / 1MB, 1)) MB)" }
