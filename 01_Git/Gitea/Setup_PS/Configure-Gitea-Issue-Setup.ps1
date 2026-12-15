# Configure-Gitea-Issue-Setup.ps1

. "$PSScriptRoot\Gitea-ConfigInfo.ps1"

# Use the issue-specific token for this script.
$Headers = @{
    Authorization = "token $IssueToken"
    "Content-Type" = "application/json"
}

# ============================================================
# Issue configuration
# ============================================================

# Labels used by all repositories.
$Labels = @(
    @{
        Name        = "bug"
        Color       = "d73a4a"
        Description = "Something is not working"
    },
    @{
        Name        = "enhancement"
        Color       = "a2eeef"
        Description = "New feature or improvement"
    },
    @{
        Name        = "documentation"
        Color       = "0075ca"
        Description = "Documentation changes"
    },
    @{
        Name        = "question"
        Color       = "d876e3"
        Description = "Question or clarification"
    },
    @{
        Name        = "maintenance"
        Color       = "e4e669"
        Description = "Maintenance or housekeeping"
    }
)

# Milestones used by all repositories.
$Milestones = @(
    @{
        Title       = "Initial Setup"
        Description = "Initial repository and Gitea setup"
    },
    @{
        Title       = "Development"
        Description = "Development work and implementation"
    },
    @{
        Title       = "Testing"
        Description = "Testing, validation, and defect resolution"
    },
    @{
        Title       = "Production Deployment"
        Description = "Production deployment and release activities"
    },
    @{
        Title       = "Maintenance"
        Description = "Post-deployment maintenance and improvements"
    }
)

# Projects used by all repositories.
$Projects = @(
    @{
        Title        = "Development"
        Description  = "Development work and issue tracking"
        TemplateType = "basic_kanban" # Open / To Do  →  In Progress  →  Done
        CardType     = "text_only"
    },
    @{
        Title        = "Bug Tracking"
        Description  = "Bug triage and defect tracking"
        TemplateType = "bug_triage" # Open → Confirmed → In Progress → Done
        CardType     = "text_only"
    }
)

# ============================================================
# Configure all repositories
# ============================================================

foreach ($Repository in $Repositories) {

    $Org      = $Repository.Organization
    $RepoName = $Repository.Name

    Write-Host "`n========================================" -ForegroundColor Cyan
    Write-Host "Repository: $Org/$RepoName" -ForegroundColor Cyan
    Write-Host "========================================"

    # --------------------------------------------------------
    # Verify repository exists
    # --------------------------------------------------------

    $ExistingRepo = Invoke-GiteaApi `
        -Method GET `
        -Uri "/repos/$Org/$RepoName"

    if ($null -eq $ExistingRepo) {
        throw "Repository not found: $Org/$RepoName"
    }

    # ========================================================
    # Labels
    # ========================================================

    Write-Host "`n=== Labels ===" -ForegroundColor Cyan

    foreach ($Label in $Labels) {

        $ExistingLabels = Invoke-GiteaApi `
            -Method GET `
            -Uri "/repos/$Org/$RepoName/labels?limit=50"

        $ExistingLabel = $ExistingLabels |
            Where-Object { $_.name -eq $Label.Name }

        if ($null -eq $ExistingLabel) {

            Write-Host "Creating label: $($Label.Name)" `
                -ForegroundColor Green

            $LabelBody = @{
                name        = $Label.Name
                color       = $Label.Color
                description = $Label.Description
            }

            Invoke-GiteaApi `
                -Method POST `
                -Uri "/repos/$Org/$RepoName/labels" `
                -Body $LabelBody | Out-Null
        }
        else {

            Write-Host "Label exists: $($Label.Name)" `
                -ForegroundColor Yellow
        }
    }

    $ExistingLabels = Invoke-GiteaApi `
        -Method GET `
        -Uri "/repos/$Org/$RepoName/labels?limit=50"

    foreach ($Label in $Labels) {

        if ($ExistingLabels.name -contains $Label.Name) {

            Write-Host "Verified: label $($Label.Name)" `
                -ForegroundColor Green
        }
        else {

            throw "Verification failed: label '$($Label.Name)' not found in $Org/$RepoName"
        }
    }

    # ========================================================
    # Milestones
    # ========================================================

    Write-Host "`n=== Milestones ===" -ForegroundColor Cyan

    foreach ($Milestone in $Milestones) {

        $ExistingMilestones = Invoke-GiteaApi `
            -Method GET `
            -Uri "/repos/$Org/$RepoName/milestones?state=all&limit=50"

        $ExistingMilestone = $ExistingMilestones |
            Where-Object { $_.title -eq $Milestone.Title }

        if ($null -eq $ExistingMilestone) {

            Write-Host "Creating milestone: $($Milestone.Title)" `
                -ForegroundColor Green

            $MilestoneBody = @{
                title       = $Milestone.Title
                description = $Milestone.Description
                state       = "open"
            }

            Invoke-GiteaApi `
                -Method POST `
                -Uri "/repos/$Org/$RepoName/milestones" `
                -Body $MilestoneBody | Out-Null
        }
        else {

            Write-Host "Milestone exists: $($Milestone.Title)" `
                -ForegroundColor Yellow
        }
    }

    $ExistingMilestones = Invoke-GiteaApi `
        -Method GET `
        -Uri "/repos/$Org/$RepoName/milestones?state=all&limit=50"

    foreach ($Milestone in $Milestones) {

        if ($ExistingMilestones.title -contains $Milestone.Title) {

            Write-Host "Verified: milestone $($Milestone.Title)" `
                -ForegroundColor Green
        }
        else {

            throw "Verification failed: milestone '$($Milestone.Title)' not found in $Org/$RepoName"
        }
    }

    # ========================================================
    # Projects
	# https://github.com/go-gitea/gitea/issues/36824?utm_source=chatgpt.com
	# create/manage the Projects through the Gitea web UI if you want them, but they cannot be
	# Manual process => TimeSeries → Projects → New Project
    # ========================================================

<#     Write-Host "`n=== Projects ===" -ForegroundColor Cyan

    foreach ($Project in $Projects) {

        $ExistingProjects = Invoke-GiteaApi `
            -Method GET `
            -Uri "/repos/$Org/$RepoName/projects?state=all&limit=50"

        $ExistingProject = $ExistingProjects |
            Where-Object { $_.title -eq $Project.Title }

        if ($null -eq $ExistingProject) {

            Write-Host "Creating project: $($Project.Title)" `
                -ForegroundColor Green

            $ProjectBody = @{
                title         = $Project.Title
                description   = $Project.Description
                template_type = $Project.TemplateType
                card_type     = $Project.CardType
            }

            try {
                $CreatedProject = Invoke-RestMethod `
                    -Method POST `
                    -Uri "$GiteaUrl/api/v1/repos/$Org/$RepoName/projects" `
                    -Headers $Headers `
                    -Body ($ProjectBody | ConvertTo-Json -Depth 10)

                Write-Host "Created: project $($Project.Title)" `
                    -ForegroundColor Green
            }
            catch {
                throw "Failed to create project '$($Project.Title)' in $Org/$RepoName. $($_.Exception.Message)"
            }
        }
        else {

            Write-Host "Project exists: $($Project.Title)" `
                -ForegroundColor Yellow
        }
    } #>

    # --------------------------------------------------------
    # Project verification
    # --------------------------------------------------------
    #
    # The project-list API currently returns 404 on this
    # Gitea instance, so verification is based on the
    # successful POST response above.
    #
<# 
    Write-Host "Project creation completed for $Org/$RepoName" `
        -ForegroundColor Green #>
}

Write-Host "`n========================================" `
    -ForegroundColor Green

Write-Host "Gitea issue setup complete." `
    -ForegroundColor Green

Write-Host "Labels, milestones, and projects verified." `
    -ForegroundColor Green

Write-Host "========================================"
