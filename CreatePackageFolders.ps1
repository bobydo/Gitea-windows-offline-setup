# ============================================================
# SCADA VM Offline Package Folder Structure
# ============================================================

$Root = $PSScriptRoot   # folder that contains this script (package root, e.g. C:\SCADA_VM_Packages)

$Folders = @(
    "00_Documentation",

    "01_Git",
    "01_Git\Gitea",
    "01_Git\Git",
    "01_Git\GitExtensions",

    "02_VSCode",
    "02_VSCode\Extensions",

    "03_DotNet",

    "04_Python",

    "05_PowerShell",

    "06_SQL",

    "07_Testing",
    "07_Testing\Playwright",
    "07_Testing\RobotFramework",

    "08_Other",

    "99_Checksums",

    "Logs"
)

Write-Host "Creating SCADA VM package structure..." -ForegroundColor Cyan
Write-Host "Root: $Root"
Write-Host ""

foreach ($Folder in $Folders) {

    $Path = Join-Path $Root $Folder

    if (-not (Test-Path $Path)) {
        New-Item -ItemType Directory -Path $Path -Force | Out-Null
        Write-Host "[CREATED] $Path" -ForegroundColor Green
    }
    else {
        Write-Host "[EXISTS ] $Path" -ForegroundColor DarkGray
    }
}

Write-Host ""
Write-Host "Folder structure ready." -ForegroundColor Green