# ============================================================
# Prepare-Python-Offline.ps1
#
# Prepare Python packages for an offline SCADA VM.
#
# Root:
# <package root> = folder containing this script (e.g. C:\SCADA_VM_Packages)
#
# Input:
#   04_Python\requirements.txt
#
# Output:
#   04_Python\Wheelhouse
#   04_Python\Python-Package-Manifest.csv
#   04_Python\Offline-Test
#
# Process:
#   1. Check Python/pip
#   2. Read requirements.txt
#   3. Download packages + dependencies
#   4. Create SHA256 manifest
#   5. Test installation without Internet
#
# NOTE:
# This script prepares packages. It does NOT install them into
# the normal laptop Python environment.
# ============================================================

$Root = $PSScriptRoot   # folder that contains this script (package root, e.g. C:\SCADA_VM_Packages)

$PythonRoot      = Join-Path $Root "04_Python"
$Requirements    = Join-Path $PythonRoot "requirements.txt"
$Wheelhouse      = Join-Path $PythonRoot "Wheelhouse"
$OfflineTestRoot = Join-Path $PythonRoot "Offline-Test"
$Manifest        = Join-Path $PythonRoot "Python-Package-Manifest.csv"
$LogDir          = Join-Path $Root "Logs"
$LogFile         = Join-Path $LogDir "Python-Preparation.log"

New-Item -ItemType Directory -Path $PythonRoot -Force | Out-Null
New-Item -ItemType Directory -Path $Wheelhouse -Force | Out-Null
New-Item -ItemType Directory -Path $OfflineTestRoot -Force | Out-Null
New-Item -ItemType Directory -Path $LogDir -Force | Out-Null

function Write-Log {
    param(
        [string]$Message,
        [string]$Color = "Gray"
    )

    $Timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    "$Timestamp`t$Message" | Add-Content -Path $LogFile
    Write-Host $Message -ForegroundColor $Color
}

Write-Log "============================================================" "Cyan"
Write-Log "Python Offline Package Preparation" "Cyan"
Write-Log "Root: $Root" "Cyan"
Write-Log "============================================================" "Cyan"

# ------------------------------------------------------------
# Check Python
# ------------------------------------------------------------

$PythonCommand = Get-Command python -ErrorAction SilentlyContinue

if (-not $PythonCommand) {
    Write-Log "[ERROR] Python was not found in PATH." "Red"
    Write-Log "Install Python first, then run this script again." "Yellow"
    exit 1
}

Write-Log "[OK] Python found: $($PythonCommand.Source)" "Green"

$PythonVersion = & python --version 2>&1
Write-Log "[INFO] $PythonVersion" "Cyan"

# ------------------------------------------------------------
# Check pip
# ------------------------------------------------------------

$PipCheck = & python -m pip --version 2>&1

if ($LASTEXITCODE -ne 0) {
    Write-Log "[ERROR] pip is not available." "Red"
    exit 1
}

Write-Log "[OK] $PipCheck" "Green"

# ------------------------------------------------------------
# Check requirements.txt
# ------------------------------------------------------------

if (-not (Test-Path $Requirements)) {

    @"
# Python packages required by the SCADA VM
#
# Add one package per line.
#
# Examples:
# pandas
# numpy
# requests
# pyodbc
# openpyxl
# robotframework
#
# You can also pin versions:
# pandas==2.3.2
# numpy==2.3.3
"@ | Set-Content -Path $Requirements -Encoding UTF8

    Write-Log "[CREATED] $Requirements" "Yellow"
    Write-Log "Add the required packages to requirements.txt and run again." "Yellow"

    exit 0
}

# Remove blank lines and comments for validation.
$RequirementsContent = Get-Content $Requirements |
    Where-Object {
        $_.Trim() -ne "" -and
        -not $_.Trim().StartsWith("#")
    }

if ($RequirementsContent.Count -eq 0) {
    Write-Log "[ERROR] requirements.txt contains no packages." "Red"
    exit 1
}

Write-Log "[OK] requirements.txt contains $($RequirementsContent.Count) package entries." "Green"

# ------------------------------------------------------------
# Upgrade pip on laptop
# ------------------------------------------------------------

Write-Log ""
Write-Log "Checking pip..." "Cyan"

& python -m pip install --upgrade pip

if ($LASTEXITCODE -ne 0) {
    Write-Log "[ERROR] Could not update pip." "Red"
    exit 1
}

# ------------------------------------------------------------
# Download package dependency tree
# ------------------------------------------------------------

Write-Log ""
Write-Log "Downloading Python packages and dependencies..." "Cyan"
Write-Log "Destination: $Wheelhouse" "DarkGray"

& python -m pip download `
    --requirement $Requirements `
    --dest $Wheelhouse `
    --only-binary=:all:

if ($LASTEXITCODE -ne 0) {

    Write-Log "[ERROR] pip download failed." "Red"
    Write-Log "Some packages may not provide compatible wheels." "Yellow"
    Write-Log "Check the error above. You may need a source package or a compatible Python version." "Yellow"

    exit 1
}

Write-Log "[OK] Package download completed." "Green"

# ------------------------------------------------------------
# Create SHA256 manifest
# ------------------------------------------------------------

Write-Log ""
Write-Log "Creating SHA256 manifest..." "Cyan"

$Records = @()

Get-ChildItem -Path $Wheelhouse -File | Sort-Object Name | ForEach-Object {

    $Hash = Get-FileHash -Path $_.FullName -Algorithm SHA256

    $Records += [PSCustomObject]@{
        FileName = $_.Name
        SizeBytes = $_.Length
        SHA256 = $Hash.Hash
        Created = $_.LastWriteTime.ToString("yyyy-MM-dd HH:mm:ss")
    }
}

if ($Records.Count -eq 0) {
    Write-Log "[ERROR] Wheelhouse is empty." "Red"
    exit 1
}

$Records | Export-Csv -Path $Manifest -NoTypeInformation -Encoding UTF8

Write-Log "[OK] $($Records.Count) package files recorded." "Green"
Write-Log "Manifest: $Manifest" "DarkGray"

# ------------------------------------------------------------
# Offline installation test
# ------------------------------------------------------------

Write-Log ""
Write-Log "============================================================" "Cyan"
Write-Log "Offline installation test" "Cyan"
Write-Log "============================================================" "Cyan"

$TestVenv = Join-Path $OfflineTestRoot "venv"

if (Test-Path $TestVenv) {
    Write-Log "[CLEANUP] Removing previous test environment..." "Yellow"

    Remove-Item $TestVenv -Recurse -Force
}

Write-Log "[TEST] Creating temporary virtual environment..." "Cyan"

& python -m venv $TestVenv

if ($LASTEXITCODE -ne 0) {
    Write-Log "[ERROR] Could not create virtual environment." "Red"
    exit 1
}

$TestPython = Join-Path $TestVenv "Scripts\python.exe"

if (-not (Test-Path $TestPython)) {
    Write-Log "[ERROR] Test Python was not created." "Red"
    exit 1
}

Write-Log "[TEST] Installing from Wheelhouse with --no-index..." "Cyan"

& $TestPython -m pip install `
    --no-index `
    --find-links $Wheelhouse `
    --requirement $Requirements

if ($LASTEXITCODE -ne 0) {

    Write-Log "[FAIL] Offline installation test FAILED." "Red"
    Write-Log "The wheelhouse does not contain everything required." "Yellow"
    Write-Log "DO NOT transfer this Python package set to the SCADA VM yet." "Yellow"

    exit 1
}

Write-Log "[PASS] Offline installation test succeeded." "Green"

# ------------------------------------------------------------
# Generate installed package list
# ------------------------------------------------------------

$InstalledPackages = Join-Path $PythonRoot "Offline-Test-Installed-Packages.txt"

& $TestPython -m pip list --format=freeze |
    Set-Content -Path $InstalledPackages -Encoding UTF8

Write-Log "[OK] Installed package list: $InstalledPackages" "Green"

# ------------------------------------------------------------
# Finish
# ------------------------------------------------------------

Write-Log ""
Write-Log "============================================================" "Green"
Write-Log "PYTHON OFFLINE PACKAGE PREPARATION PASSED" "Green"
Write-Log "============================================================" "Green"

Write-Log "Wheelhouse: $Wheelhouse" "Green"
Write-Log "Manifest:   $Manifest" "Green"
Write-Log "Test:       $OfflineTestRoot" "Green"
Write-Log "Log:        $LogFile" "Green"

Write-Log ""
Write-Log "IMPORTANT: For the strongest offline test, disconnect the" "Yellow"
Write-Log "laptop from the Internet and run this script again." "Yellow"
