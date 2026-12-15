# Configure-SQLExpress-TCP1433.ps1
# PowerShell 5.1
# Run this script from "PowerShell - Run as administrator".

$instance = 'MSSQL$SQLEXPRESS'
$regTcp   = 'HKLM:\SOFTWARE\Microsoft\Microsoft SQL Server\MSSQL17.SQLEXPRESS\MSSQLServer\SuperSocketNetLib\Tcp'
$regIpAll = "$regTcp\IPAll"

Write-Host "=== SQL Server Express TCP/IP configuration ===" -ForegroundColor Cyan
Write-Host ""

# Confirm Administrator privileges
$principal = New-Object Security.Principal.WindowsPrincipal(
    [Security.Principal.WindowsIdentity]::GetCurrent()
)
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host "ERROR: Please run PowerShell as Administrator." -ForegroundColor Red
    Read-Host "Press Enter to exit"
    exit 1
}

# Check service
$service = Get-Service -Name $instance -ErrorAction SilentlyContinue
if (-not $service) {
    Write-Host "ERROR: SQL Server Express service '$instance' was not found." -ForegroundColor Red
    Read-Host "Press Enter to exit"
    exit 1
}

Write-Host "SQL Server service: $($service.Status)" -ForegroundColor Green

# Enable TCP/IP
Set-ItemProperty -Path $regTcp -Name Enabled -Value 1

# Use static TCP port 1433 instead of dynamic ports
Set-ItemProperty -Path $regIpAll -Name TcpDynamicPorts -Value ''
Set-ItemProperty -Path $regIpAll -Name TcpPort -Value '1433'

Write-Host "TCP/IP enabled." -ForegroundColor Green
Write-Host "TCP port configured: 1433" -ForegroundColor Green
Write-Host ""

# Restart SQL Server Express
Write-Host "Restarting SQL Server Express..." -ForegroundColor Yellow
Restart-Service -Name $instance -Force -ErrorAction Stop

Start-Sleep -Seconds 3

$service = Get-Service -Name $instance
Write-Host "SQL Server service after restart: $($service.Status)" -ForegroundColor Green

# Verify registry settings
$config = Get-ItemProperty -Path $regIpAll
Write-Host ""
Write-Host "Configured values:" -ForegroundColor Cyan
Write-Host "  TCP Enabled       : $((Get-ItemProperty $regTcp).Enabled)"
Write-Host "  Dynamic TCP Ports : '$($config.TcpDynamicPorts)'"
Write-Host "  TCP Port          : '$($config.TcpPort)'"

# Verify port 1433 is listening
Start-Sleep -Seconds 2
$listening = Get-NetTCPConnection -LocalPort 1433 -State Listen -ErrorAction SilentlyContinue

Write-Host ""
if ($listening) {
    Write-Host "SUCCESS: SQL Server is listening on TCP port 1433." -ForegroundColor Green
    $listening | Select-Object LocalAddress, LocalPort, State | Format-Table -AutoSize
}
else {
    Write-Host "WARNING: TCP 1433 is NOT listening." -ForegroundColor Red
    Write-Host "Check the SQL Server ERRORLOG and firewall settings." -ForegroundColor Yellow
}

Write-Host ""
Read-Host "Press Enter to exit"
