# wsl-recover.ps1: bring WSL2 back after the VM wedged.
#
# Symptom: every `wsl` call returns Wsl/Service/E_UNEXPECTED ("Catastrophic failure"),
# usually after a guest OOM. This stops WSL, kills its leftover processes, restarts the
# WSL service, checks host disk (the distro's ext4.vhdx lives on the host drive), and
# verifies with a real command inside the distro.
#
# Run in an elevated PowerShell:  powershell -ExecutionPolicy Bypass -File wsl-recover.ps1
# Optional: -Distro <name> to verify a specific distro (default: the default distro).
#Requires -RunAsAdministrator
param([string]$Distro = "")

$ErrorActionPreference = "Continue"

Write-Host "1/4 wsl --shutdown"
wsl.exe --shutdown 2>$null
Start-Sleep -Seconds 3

Write-Host "2/4 kill leftover WSL processes"
foreach ($p in "wsl", "wslhost", "wslrelay", "wslservice") {
    Get-Process -Name $p -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
}

Write-Host "3/4 restart the WSL service"
# WslService on the Store build of WSL, LxssManager on the old inbox build.
$svc = Get-Service -Name WslService, LxssManager -ErrorAction SilentlyContinue | Select-Object -First 1
if ($svc) {
    Restart-Service -Name $svc.Name -Force
    Write-Host "  restarted $($svc.Name)"
} else {
    Write-Warning "no WslService or LxssManager service found"
}

# A full host drive breaks the VM the same way: the distro's vhdx cannot grow.
$drive = Get-PSDrive -Name C
$freeGb = [math]::Round($drive.Free / 1GB, 1)
if ($freeGb -lt 20) { Write-Warning "C: has only $freeGb GB free; the WSL vhdx lives there" }
else { Write-Host "  C: free: $freeGb GB" }

Write-Host "4/4 verify"
$wslArgs = @()
if ($Distro) { $wslArgs += @("-d", $Distro) }
$out = & wsl.exe @wslArgs -e sh -c "echo wsl-ok; uptime; free -g | head -2" 2>&1
$out | ForEach-Object { Write-Host "  $_" }
if (($out -join "`n") -match "wsl-ok") {
    Write-Host "WSL is back. Jobs and tmux sessions that were running are gone; restart them from their checkpoints."
    exit 0
}
Write-Error "WSL did not come back. Next: reboot the host, or check 'wsl --status' and the vhdx drive."
exit 1
