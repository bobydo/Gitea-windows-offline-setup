# Configure-Gitea-Repositories.ps1

. "$PSScriptRoot\Gitea-ConfigInfo.ps1"

# ============================================================
# Create repositories and assign them to existing teams
# ============================================================

Write-Host "`n=== Repositories ===" -ForegroundColor Cyan

foreach ($Repository in $Repositories) {

    $Org = $Repository.Organization
    $RepoName = $Repository.Name

    # --------------------------------------------------------
    # Check repository
    # --------------------------------------------------------

    $ExistingRepo = Invoke-GiteaApi `
        -Method GET `
        -Uri "/repos/$Org/$RepoName"

    if ($null -eq $ExistingRepo) {

        Write-Host "Creating repository: $Org/$RepoName" `
            -ForegroundColor Green

        $RepoBody = @{
            name        = $RepoName
            description = $Repository.Description
            private     = $true
            auto_init   = $false
        }

        $ExistingRepo = Invoke-GiteaApi `
            -Method POST `
            -Uri "/orgs/$Org/repos" `
            -Body $RepoBody

        Write-Host "Created: $Org/$RepoName"
    }
    else {

        Write-Host "Repository exists: $Org/$RepoName" `
            -ForegroundColor Yellow
    }

    # --------------------------------------------------------
    # Check required team
    # --------------------------------------------------------

    $ExistingTeams = Invoke-GiteaApi `
        -Method GET `
        -Uri "/orgs/$Org/teams?limit=50"

    $ExistingTeam = $ExistingTeams |
        Where-Object { $_.name -eq $Repository.TeamName }

    if ($null -eq $ExistingTeam) {

        throw "Required team not found: $Org/$($Repository.TeamName)"
    }

    # --------------------------------------------------------
    # Assign repository to team
    # --------------------------------------------------------

    Write-Host "Assigning $RepoName -> $($Repository.TeamName)"

    Invoke-GiteaApi `
        -Method PUT `
        -Uri "/teams/$($ExistingTeam.id)/repos/$Org/$RepoName" | Out-Null

    # --------------------------------------------------------
    # Verify repository assignment
    # --------------------------------------------------------

    $TeamRepos = Invoke-GiteaApi `
        -Method GET `
        -Uri "/teams/$($ExistingTeam.id)/repos?limit=50"

    $RepoVerified = $TeamRepos |
        Where-Object { $_.name -eq $RepoName }

    if ($null -ne $RepoVerified) {

        Write-Host "Verified: $RepoName -> $($Repository.TeamName)" `
            -ForegroundColor Green
    }
    else {

        throw "Verification failed: $RepoName is not assigned to $($Repository.TeamName)"
    }
}

Write-Host "`n========================================" `
    -ForegroundColor Green

Write-Host "Gitea repository provisioning complete." `
    -ForegroundColor Green

Write-Host "`n=== Administrator Access ===" -ForegroundColor Cyan

$Me = Invoke-GiteaApi `
    -Method GET `
    -Uri "/user"

if ($Me.is_admin) {

    Write-Host "Verified: $($Me.login) is a Gitea administrator" `
        -ForegroundColor Green
}
else {

    throw "Verification failed: $($Me.login) is not a Gitea administrator"
}
