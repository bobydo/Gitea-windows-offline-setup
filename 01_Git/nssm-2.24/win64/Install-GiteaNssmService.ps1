# Install-GiteaNssmService.ps1
# PowerShell 5.1 - Run as Administrator.
# Gitea should be stopped before running this script.

# is not digitally signed issue
# Unblock-File ".\Install-GiteaNssmService.ps1"

$ServiceName = "Gitea"
$GiteaRoot = "C:\SCADA_VM_Packages\01_Git\Gitea"   # adjust to your Gitea folder
$GiteaExe  = Join-Path $GiteaRoot "gitea-1.27.1-windows-4.0-amd64.exe"
$NssmExe   = Join-Path $GiteaRoot "nssm-2.24\win64\nssm.exe"
$LogDir    = Join-Path $GiteaRoot "log"

# Require Administrator
$p = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw "Please run PowerShell as Administrator."
}

# Check files
if (-not (Test-Path -LiteralPath $GiteaExe -PathType Leaf)) {
    throw "Gitea executable not found: $GiteaExe"
}
if (-not (Test-Path -LiteralPath $NssmExe -PathType Leaf)) {
    throw "NSSM executable not found: $NssmExe"
}
if (-not (Test-Path -LiteralPath $LogDir)) {
    New-Item -ItemType Directory -Path $LogDir -Force | Out-Null
}

# Remove an existing Gitea service so this script creates a clean configuration.
$existing = Get-Service -Name $ServiceName -ErrorAction SilentlyContinue
if ($existing) {
    if ($existing.Status -ne "Stopped") {
        Stop-Service -Name $ServiceName -Force -ErrorAction SilentlyContinue
        Start-Sleep -Seconds 2
    }
    & $NssmExe remove $ServiceName confirm
    Start-Sleep -Seconds 2
}

# Install Gitea through NSSM.
& $NssmExe install $ServiceName $GiteaExe web
if ($LASTEXITCODE -ne 0) {
    throw "NSSM installation failed. Exit code: $LASTEXITCODE"
}

# Configure service.
& $NssmExe set $ServiceName AppDirectory $GiteaRoot
& $NssmExe set $ServiceName Start SERVICE_AUTO_START
& $NssmExe set $ServiceName AppExit Default Restart
& $NssmExe set $ServiceName AppRestartDelay 5000
& $NssmExe set $ServiceName AppStdout (Join-Path $LogDir "gitea-service-stdout.log")
& $NssmExe set $ServiceName AppStderr (Join-Path $LogDir "gitea-service-stderr.log")

# Start service.
Start-Service -Name $ServiceName
Start-Sleep -Seconds 3

$svc = Get-Service -Name $ServiceName

Write-Host ""
Write-Host "=== Gitea Service ===" -ForegroundColor Cyan
Write-Host "Status : $($svc.Status)"
Write-Host "Start  : $($svc.StartType)"
Write-Host ""

Write-Host "NSSM application:" -ForegroundColor Cyan
& $NssmExe get $ServiceName Application
Write-Host "NSSM directory:" -ForegroundColor Cyan
& $NssmExe get $ServiceName AppDirectory
Write-Host "NSSM arguments:" -ForegroundColor Cyan
& $NssmExe get $ServiceName AppParameters

if ($svc.Status -eq "Running") {
    Write-Host ""
    Write-Host "SUCCESS: Gitea is running as a Windows service." -ForegroundColor Green
    Write-Host "Open http://localhost:3000" -ForegroundColor Green
} else {
    Write-Host ""
    Write-Host "WARNING: Gitea is not running. Check $LogDir" -ForegroundColor Yellow
}

Read-Host "Press Enter to exit"
