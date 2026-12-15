# Configure-Teams-Members.ps1

. "$PSScriptRoot\Gitea-ConfigInfo.ps1"

# ============================================================
# 1. Create users
# ============================================================

Write-Host "`n=== Users ===" -ForegroundColor Cyan

foreach ($User in $Users) {

    $ExistingUser = Invoke-GiteaApi `
        -Method GET `
        -Uri "/users/$($User.Username)"

    if ($null -eq $ExistingUser) {

        Write-Host "Creating user: $($User.Username)" `
            -ForegroundColor Green

        $UserBody = @{
            username             = $User.Username
            email                = $User.Email
            full_name            = $User.FullName
            password             = $InitialPassword
            must_change_password = $true
            restricted           = $false
            send_notify          = $false
            visibility           = "private"
        }

        Invoke-GiteaApi `
            -Method POST `
            -Uri "/admin/users" `
            -Body $UserBody | Out-Null

        Write-Host "Created: $($User.Username)"
    }
    else {

        Write-Host "User already exists: $($User.Username)" `
            -ForegroundColor Yellow
    }
}

# ============================================================
# 2. Create organizations
# ============================================================

Write-Host "`n=== Organizations ===" -ForegroundColor Cyan

foreach ($Team in $Teams) {

    $ExistingOrg = Invoke-GiteaApi `
        -Method GET `
        -Uri "/orgs/$($Team.Organization)"

    if ($null -eq $ExistingOrg) {

        Write-Host "Creating organization: $($Team.Organization)" `
            -ForegroundColor Green

        $OrgBody = @{
            username    = $Team.Organization
            full_name   = $Team.FullName
            description = $Team.Description
            visibility  = "private"
        }

        Invoke-GiteaApi `
            -Method POST `
            -Uri "/orgs" `
            -Body $OrgBody | Out-Null
    }
    else {

        Write-Host "Organization exists: $($Team.Organization)" `
            -ForegroundColor Yellow
    }
}

# ============================================================
# 3. Create teams and add members
# ============================================================

Write-Host "`n=== Teams ===" -ForegroundColor Cyan

foreach ($Team in $Teams) {

    $Org = $Team.Organization

    $ExistingTeams = Invoke-GiteaApi `
        -Method GET `
        -Uri "/orgs/$Org/teams?limit=50"

    $ExistingTeam = $ExistingTeams |
        Where-Object { $_.name -eq $Team.TeamName }

    if ($null -eq $ExistingTeam) {

        Write-Host "Creating team: $($Team.TeamName)" `
            -ForegroundColor Green

        $TeamBody = @{
            name                      = $Team.TeamName
            description               = "$($Team.FullName) members"
            permission                = "write"
            includes_all_repositories = $false
            can_create_org_repo       = $false
            units                     = @(
                "repo.code"
                "repo.issues"
                "repo.pulls"
                "repo.releases"
                "repo.wiki"
                "repo.projects"
                "repo.packages"
                "repo.actions"    # required for the repository Actions (CI/CD) tab
            )
        }

        $ExistingTeam = Invoke-GiteaApi `
            -Method POST `
            -Uri "/orgs/$Org/teams" `
            -Body $TeamBody
    }
    else {

        Write-Host "Team exists: $($Team.TeamName)" `
            -ForegroundColor Yellow
    }

    foreach ($Username in $Team.Members) {

        Write-Host "Adding $Username -> $($Team.TeamName)"

        Invoke-GiteaApi `
            -Method PUT `
            -Uri "/teams/$($ExistingTeam.id)/members/$Username" | Out-Null
    }

    $Members = Invoke-GiteaApi `
        -Method GET `
        -Uri "/teams/$($ExistingTeam.id)/members?limit=50"

    foreach ($Username in $Team.Members) {

        if ($Members.login -contains $Username) {

            Write-Host "Verified: $Username -> $($Team.TeamName)" `
                -ForegroundColor Green
        }
        else {

            throw "Verification failed: $Username is not a member of $($Team.TeamName)"
        }
    }
}

Write-Host "`n========================================" `
    -ForegroundColor Green

Write-Host "Gitea team provisioning complete." `
    -ForegroundColor Green

Write-Host "========================================"
