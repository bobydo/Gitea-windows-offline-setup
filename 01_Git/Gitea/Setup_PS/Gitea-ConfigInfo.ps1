# Gitea-ConfigInfo.ps1
# Get-ChildItem -Path . -Filter *.ps1 -File | Unblock-File

$GiteaUrl = "http://localhost:3000"

# ------------------------------------------------------------
# Secrets
# ------------------------------------------------------------
# Never hard-code tokens or passwords in this file.
# Set them as environment variables for the current PowerShell
# session, or the script will prompt for them:
#
#   $env:GITEA_ADMIN_TOKEN      = "<admin API token>"
#   $env:GITEA_ISSUE_TOKEN      = "<issue API token>"   # optional, defaults to admin token
#   $env:GITEA_INITIAL_PASSWORD = "<initial user password>"

function Get-GiteaSecret {
    param (
        [string]$EnvName,
        [string]$Prompt
    )

    $Value = [Environment]::GetEnvironmentVariable($EnvName)
    if ([string]::IsNullOrEmpty($Value)) {
        $Secure = Read-Host $Prompt -AsSecureString
        $Value  = [System.Net.NetworkCredential]::new("", $Secure).Password
    }
    return $Value
}

$Token = Get-GiteaSecret -EnvName "GITEA_ADMIN_TOKEN" -Prompt "Enter Gitea admin API token"

$IssueToken = $env:GITEA_ISSUE_TOKEN
if ([string]::IsNullOrEmpty($IssueToken)) {
    $IssueToken = $Token
}

$Headers = @{
    Authorization = "token $Token"
    "Content-Type" = "application/json"
}

# ------------------------------------------------------------
# Users (demo / placeholder identities - replace for real use)
# ------------------------------------------------------------

$Users = @(
    @{
        Username = "alice"
        FullName = "Alice Smith"
        Email    = "alice.smith@abc.example.com"
    },
    @{
        Username = "bob"
        FullName = "Bob Jones"
        Email    = "bob.jones@abc.example.com"
    },
    @{
        Username = "carol"
        FullName = "Carol Lee"
        Email    = "carol.lee@abc.example.com"
    }
)

# Users must change this password at first login (must_change_password = $true).
$InitialPassword = Get-GiteaSecret -EnvName "GITEA_INITIAL_PASSWORD" -Prompt "Enter initial password for new users"

# ------------------------------------------------------------
# Teams
# ------------------------------------------------------------

$Teams = @(
    @{
        Organization = "SCADA-Team"
        FullName     = "SCADA Team"
        Description  = "SCADA team"
        TeamName     = "SCADA-Members"
        Members      = @("alice", "bob")
    },
    @{
        Organization = "Leak-Detection-Team"
        FullName     = "Leak Detection Team"
        Description  = "Leak detection team"
        TeamName     = "LD-Members"
        Members      = @("carol")
    }
)

# ------------------------------------------------------------
# Repositories
# ------------------------------------------------------------

$Repositories = @(
    @{
        Organization = "SCADA-Team"
        Name         = "TimeSeries"
        Description  = "SCADA TimeSeries repository"
        TeamName     = "SCADA-Members"
    },
    @{
        Organization = "SCADA-Team"
        Name         = "ServerScript"
        Description  = "SCADA ServerScript repository"
        TeamName     = "SCADA-Members"
    },
    @{
        Organization = "Leak-Detection-Team"
        Name         = "PipelineA"
        Description  = "Pipeline A leak detection repository"
        TeamName     = "LD-Members"
    },
    @{
        Organization = "Leak-Detection-Team"
        Name         = "PipelineB"
        Description  = "Pipeline B leak detection repository"
        TeamName     = "LD-Members"
    }
)

# ------------------------------------------------------------
# Common API helper
# ------------------------------------------------------------

function Invoke-GiteaApi {
    param (
        [string]$Method,
        [string]$Uri,
        [object]$Body
    )

    $Params = @{
        Method  = $Method
        Uri     = "$GiteaUrl/api/v1$Uri"
        Headers = $Headers
    }

    if ($null -ne $Body) {
        $Params.Body = $Body | ConvertTo-Json -Depth 10
    }

    try {
        Invoke-RestMethod @Params
    }
    catch {
        if ($_.Exception.Response.StatusCode.value__ -eq 404) {
            return $null
        }

        throw
    }
}
