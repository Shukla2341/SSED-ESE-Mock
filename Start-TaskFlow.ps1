[CmdletBinding()]
param([string]$Distro, [switch]$VerifyOnly)
$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath $PSScriptRoot
if (-not $Distro) {
    $names = @(wsl.exe --list --quiet | ForEach-Object { ($_ -replace "\x00","").Trim() } | Where-Object { $_ -match '^Ubuntu' })
    if ($LASTEXITCODE -ne 0 -or !$names.Count) { throw 'Run wsl --list --verbose and check Ubuntu access.' }
    $Distro = $names[0]
}
$occupied = Get-NetTCPConnection -State Listen -ErrorAction SilentlyContinue | Where-Object LocalPort -eq 3000
if ($occupied) { throw "Port 3000 is occupied by PID $($occupied.OwningProcess). Resolve this conflict first." }
$script = if ($VerifyOnly) { 'run-verification.sh' } else { 'setup-and-deploy.sh' }
Write-Host "Running $script on $Distro from $PSScriptRoot"
wsl.exe --distribution $Distro --exec bash "./$script"
if ($LASTEXITCODE -ne 0) { throw "Ubuntu exited with code $LASTEXITCODE. Check reports." }
