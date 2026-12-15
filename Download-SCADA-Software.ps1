# ============================================================
# Download-SCADA-Software.ps1
#
# Master downloader for SCADA VM offline package preparation.
# Configuration: software.json
#
# Root:
# <package root> = folder containing this script (e.g. C:\SCADA_VM_Packages)
#
# Behavior:
#   Direct       = download automatically
#   Page         = open official download page for manual download
#   VSIX-Manual  = open VS Code Marketplace page for manual VSIX download
#   Preparation  = skip; handled by package-specific preparation scripts
#
# Existing files are NOT downloaded again.
# SHA256 manifest is generated after each successful download.
# ============================================================

$Root = $PSScriptRoot   # folder that contains this script (package root, e.g. C:\SCADA_VM_Packages)
$ConfigFile = Join-Path $Root "software.json"
$ChecksumFile = Join-Path $Root "99_Checksums\SHA256SUMS.csv"
$LogDir = Join-Path $Root "Logs"
$LogFile = Join-Path $LogDir "Download.log"

New-Item -ItemType Directory -Path $LogDir -Force | Out-Null
New-Item -ItemType Directory -Path (Join-Path $Root "99_Checksums") -Force | Out-Null

if (-not (Test-Path $ConfigFile)) {
    Write-Error "Configuration file not found: $ConfigFile"
    exit 1
}

$Items = Get-Content $ConfigFile -Raw | ConvertFrom-Json

function Write-Log {
    param(
        [string]$Message,
        [string]$Color = "Gray"
    )

    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    "$timestamp`t$Message" | Add-Content -Path $LogFile
    Write-Host $Message -ForegroundColor $Color
}

function Save-Checksum {
    param(
        [string]$FilePath,
        [object]$Item
    )

    $hash = (Get-FileHash -Path $FilePath -Algorithm SHA256).Hash
    $record = [PSCustomObject]@{
        Name           = $Item.Name
        Version        = ""
        FileName       = [System.IO.Path]::GetFileName($FilePath)
        SHA256         = $hash
        DownloadUrl    = $Item.DownloadUrl
        DownloadedDate = (Get-Date -Format "yyyy-MM-dd HH:mm:ss")
        Path           = $FilePath
    }

    if (Test-Path $ChecksumFile) {
        $record | Export-Csv -Path $ChecksumFile -Append -NoTypeInformation
    }
    else {
        $record | Export-Csv -Path $ChecksumFile -NoTypeInformation
    }
}

Write-Log "============================================================" "Cyan"
Write-Log "SCADA VM Software Download" "Cyan"
Write-Log "Root: $Root" "Cyan"
Write-Log "============================================================" "Cyan"

foreach ($Item in $Items) {

    if (-not $Item.Enabled) {
        Write-Log "[DISABLED] $($Item.Name)" "DarkGray"
        continue
    }

    $Folder = Join-Path $Root $Item.Folder
    New-Item -ItemType Directory -Path $Folder -Force | Out-Null

    switch ($Item.DownloadMode) {

        "Direct" {
            if ([string]::IsNullOrWhiteSpace($Item.FileName)) {
                Write-Log "[ERROR] $($Item.Name): FileName is empty." "Red"
                continue
            }

            $TargetFile = Join-Path $Folder $Item.FileName

            if (Test-Path $TargetFile) {
                Write-Log "[SKIP] $($Item.Name) - already exists: $TargetFile" "Yellow"
                continue
            }

            Write-Log "[DOWNLOAD] $($Item.Name)" "Cyan"
            Write-Log "           $($Item.DownloadUrl)" "DarkGray"

            try {
                Invoke-WebRequest `
                    -Uri $Item.DownloadUrl `
                    -OutFile $TargetFile `
                    -UseBasicParsing `
                    -ErrorAction Stop

                if ((Get-Item $TargetFile).Length -eq 0) {
                    Remove-Item $TargetFile -Force
                    Write-Log "[FAIL] $($Item.Name) - downloaded file is empty." "Red"
                    continue
                }

                Write-Log "[OK] $TargetFile" "Green"
                Save-Checksum -FilePath $TargetFile -Item $Item
            }
            catch {
                if (Test-Path $TargetFile) {
                    Remove-Item $TargetFile -Force
                }

                Write-Log "[FAIL] $($Item.Name) - $($_.Exception.Message)" "Red"
            }
        }

        "Page" {
            Write-Log "[MANUAL] $($Item.Name)" "Yellow"
            Write-Log "         $($Item.DownloadUrl)" "DarkGray"

            try {
                Start-Process $Item.DownloadUrl
            }
            catch {
                Write-Log "[WARN] Could not open browser: $($_.Exception.Message)" "Yellow"
            }
        }

        "VSIX-Manual" {
            Write-Log "[VSIX] $($Item.Name)" "Yellow"
            Write-Log "       Download VSIX manually from:" "DarkGray"
            Write-Log "       $($Item.DownloadUrl)" "DarkGray"

            try {
                Start-Process $Item.DownloadUrl
            }
            catch {
                Write-Log "[WARN] Could not open browser: $($_.Exception.Message)" "Yellow"
            }
        }

        "Preparation" {
            Write-Log "[PREP] $($Item.Name) - handled by package-specific preparation script." "DarkCyan"

            if (-not [string]::IsNullOrWhiteSpace($Item.DownloadUrl)) {
                Write-Log "       Reference: $($Item.DownloadUrl)" "DarkGray"
            }
        }

        default {
            Write-Log "[ERROR] Unknown DownloadMode '$($Item.DownloadMode)' for $($Item.Name)" "Red"
        }
    }
}

Write-Log ""
Write-Log "Download process completed." "Green"
Write-Log "Checksum file: $ChecksumFile" "Green"
Write-Log "Log file:      $LogFile" "Green"
