<#
Create token Admin Profile->Settings->Applications->Generate New token

Permission	Controls
User → Read	What your provisioning script can read about users
Admin → Read/Write	Allows script to create users via /admin/users
Organization → Read/Write	Allows script to create/manage organizations/teams
Repository → Read/Write	Allows script to manage repositories

Never paste the token into this file. Either set it for the session:
    $env:GITEA_ADMIN_TOKEN = "<admin API token>"
or let the script prompt for it.
#>

$GiteaUrl = "http://localhost:3000"

if ($env:GITEA_ADMIN_TOKEN) {
    $TokenPlain = $env:GITEA_ADMIN_TOKEN
}
else {
    $Token = Read-Host "Enter Gitea-Provisioning token" -AsSecureString
    $TokenPlain = [System.Net.NetworkCredential]::new("", $Token).Password
}

$Headers = @{
    Authorization = "token $TokenPlain"
}

Invoke-RestMethod `
    -Uri "$GiteaUrl/api/v1/user" `
    -Headers $Headers `
    -Method Get


<# Example output (demo values)
id                  : 1
login               : gitea-admin
login_name          :
source_id           : 0
full_name           :
email               : gitea-admin@abc.example.com
avatar_url          : http://localhost:3000/avatars/<hash>
html_url            : http://localhost:3000/gitea-admin
language            : en-US
is_admin            : True
last_login          : 2026-09-24T12:31:41-06:00
created             : 2026-09-23T15:05:50-06:00
restricted          : False
active              : True
prohibit_login      : False
location            :
website             :
description         :
visibility          : public
followers_count     : 0
following_count     : 0
starred_repos_count : 0
username            : gitea-admin #>
