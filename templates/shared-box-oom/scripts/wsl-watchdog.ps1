# wsl-watchdog.ps1: self-heal a WSL VM that died, from a Windows scheduled task.
#
# Every run checks that `wsl -e true` answers within 30 s. After 2 failed runs in a row
# it runs wsl-recover.ps1 (next to this file). With the task firing every minute, a
# wedged VM is back within about 3 minutes, unattended.
#
# Install (elevated PowerShell, as the Windows user that owns the distro):
#   powershell -ExecutionPolicy Bypass -File wsl-watchdog.ps1 -Install
# Remove:
#   powershell -ExecutionPolicy Bypass -File wsl-watchdog.ps1 -Uninstall
#
# The task must run as the distro's owner, not SYSTEM: WSL distros are per user, and
# wsl.exe under SYSTEM checks SYSTEM's (empty) distro list. It runs with highest
# privileges so the recovery can restart the WSL service. Log and state live in
# %LOCALAPPDATA%\wsl-watchdog. S4U runs the task with nobody logged on; if wsl.exe does
# not answer under it on your build, reinstall with -LogonType Interactive (runs only while
# that user is logged on).
param(
    [switch]$Install,
    [switch]$Uninstall,
    [string]$Distro = "",
    [int]$FailuresBeforeRecover = 2,
    [int]$TimeoutSec = 30,
    [ValidateSet("S4U", "Interactive")][string]$LogonType = "S4U"
)

$TaskName = "wsl-watchdog"
$StateDir = Join-Path $env:LOCALAPPDATA "wsl-watchdog"
$StateFile = Join-Path $StateDir "failures"
$LogFile = Join-Path $StateDir "watchdog.log"
New-Item -ItemType Directory -Force -Path $StateDir | Out-Null

function Log([string]$msg) {
    "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') $msg" | Add-Content -Path $LogFile
}

if ($Install) {
    $argList = "-NoProfile -NonInteractive -ExecutionPolicy Bypass -File `"$PSCommandPath`""
    if ($Distro) { $argList += " -Distro `"$Distro`"" }
    $action = New-ScheduledTaskAction -Execute "powershell.exe" -Argument $argList
    $trigger = New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(1) -RepetitionInterval (New-TimeSpan -Minutes 1)
    $principal = New-ScheduledTaskPrincipal -UserId "$env:USERDOMAIN\$env:USERNAME" -LogonType $LogonType -RunLevel Highest
    $settings = New-ScheduledTaskSettingsSet -MultipleInstances IgnoreNew -ExecutionTimeLimit (New-TimeSpan -Minutes 10) `
        -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable
    Register-ScheduledTask -TaskName $TaskName -Action $action -Trigger $trigger -Principal $principal `
        -Settings $settings -Force | Out-Null
    Write-Host "registered task '$TaskName' (every minute, as $env:USERNAME, highest privileges)"
    Write-Host "log: $LogFile"
    exit 0
}
if ($Uninstall) {
    Unregister-ScheduledTask -TaskName $TaskName -Confirm:$false -ErrorAction SilentlyContinue
    Write-Host "removed task '$TaskName'"
    exit 0
}

# One probe. wsl.exe can hang instead of failing when the VM is wedged, so time it out.
$wslArgs = @()
if ($Distro) { $wslArgs += @("-d", $Distro) }
$wslArgs += @("-e", "true")
$p = Start-Process -FilePath "wsl.exe" -ArgumentList $wslArgs -NoNewWindow -PassThru
$null = $p.Handle   # cache the handle, or ExitCode can come back empty
$healthy = $p.WaitForExit($TimeoutSec * 1000) -and $p.ExitCode -eq 0
if (-not $p.HasExited) { $p | Stop-Process -Force -ErrorAction SilentlyContinue }

$failures = 0
if (Test-Path $StateFile) { $failures = [int](Get-Content $StateFile -ErrorAction SilentlyContinue) }

if ($healthy) {
    if ($failures -gt 0) { Log "healthy again after $failures failed check(s)" }
    Set-Content -Path $StateFile -Value 0
    exit 0
}

$failures++
Set-Content -Path $StateFile -Value $failures
Log "check failed ($failures in a row)"
if ($failures -lt $FailuresBeforeRecover) { exit 1 }

Log "running wsl-recover.ps1"
$recover = Join-Path $PSScriptRoot "wsl-recover.ps1"
$recoverArgs = @("-NoProfile", "-ExecutionPolicy", "Bypass", "-File", $recover)
if ($Distro) { $recoverArgs += @("-Distro", $Distro) }
& powershell.exe @recoverArgs *>> $LogFile
if ($LASTEXITCODE -eq 0) {
    Log "recovered"
    Set-Content -Path $StateFile -Value 0
    exit 0
}
Log "recovery failed (exit $LASTEXITCODE); will retry next run"
exit 1
