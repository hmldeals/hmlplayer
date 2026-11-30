# Build HML Player, bundle it into dist\HMLPlayer, and create the installer
# dist\HMLPlayer-Setup-<version>.exe. Needs MSYS2 UCRT64 with nsis installed.
$ErrorActionPreference = "Continue"
Set-Location $PSScriptRoot

& "$PSScriptRoot\build.ps1"
if ($LASTEXITCODE -ne 0) { Write-Host "Build failed"; exit 1 }

# deploy.sh needs the Unix tools (rm, find, sed...) that ship with Git Bash.
$env:PATH = "C:\Program Files\Git\usr\bin;$env:PATH"
& "C:\Program Files\Git\usr\bin\bash.exe" "$PSScriptRoot/tools/deploy.sh"
if ($LASTEXITCODE -ne 0) { Write-Host "Deploy failed"; exit 1 }

$env:PATH = "C:\msys64\ucrt64\bin;$env:PATH"
Push-Location "$PSScriptRoot\installer"
makensis -V2 hmlplayer.nsi
$code = $LASTEXITCODE
Pop-Location
if ($code -ne 0) { Write-Host "Installer build failed"; exit 1 }

Get-ChildItem "$PSScriptRoot\dist\HMLPlayer-Setup-*.exe" | ForEach-Object { "Installer: $($_.FullName) ($([math]::Round($_.Length / 1MB)) MB)" }
