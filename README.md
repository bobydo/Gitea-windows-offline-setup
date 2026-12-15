# Gitea on a Windows SCADA VM: Offline Setup and Auto-Configuration (Demo)

This demo shows how to stand up a self-hosted **Gitea** Git server on an offline Windows SCADA VM for the **ABC** team. It covers:

- installing SQL Server Express as the database
- running Gitea and the Gitea Actions Runner as Windows services through **NSSM**
- setting up users, organizations, teams, repositories, labels and milestones with **PowerShell scripts** that call the Gitea REST API

> All people, emails and passwords in this repository are **demo placeholders**
> (Alice, Bob and Carol at `abc.example.com`). Replace them with your own values when you deploy.

![Gitea composites, repositories and CI/CD workflow architecture](01_Git/Gitea_Composites_Repo_CICD_Workflow_Architecture.png)

---

## 1. Key Components

| # | Component | Role | Where in this repo |
| --- | --- | --- | --- |
| 1 | **Offline package builder** | Downloads every installer once on an internet-connected PC and records SHA-256 checksums, so the SCADA VM can be built fully offline. | `CreatePackageFolders.ps1`, `Download-SCADA-Software.ps1`, `Prepare-Python-Offline.ps1`, `software.json`, `99_Checksums/` |
| 2 | **SQL Server Express** | Database that stores Gitea's users, teams, issues and settings. It listens on static TCP port 1433. | `01_Git/Gitea/SQLExpress/`, `01_Git/Gitea/TroubleShooting/Configure-SQLExpress-TCP1433.ps1` |
| 3 | **SSMS (offline)** | Creates the `gitea` database and SQL login. | `01_Git/Gitea/SSMS_Offline/`, `01_Git/Gitea/TroubleShooting/CreateUserForInstall.sql` |
| 4 | **Gitea server** | The Git website at `http://<scada-vm>:3000`. It hosts repositories, wiki, issues and Actions. | `01_Git/Gitea/` (the `.exe` is downloaded, not committed) |
| 5 | **NSSM** | Wraps `gitea.exe web` and the runner as Windows services that start automatically and restart on failure. | `01_Git/nssm-2.24/`, `01_Git/nssm-2.24/win64/Install-GiteaNssmService.ps1` |
| 6 | **Provisioning scripts** | Create users, organizations, teams, repositories, labels and milestones through the Gitea API. They are idempotent: each one checks, creates if missing, then verifies. | `01_Git/Gitea/Setup_PS/` |
| 7 | **Gitea Actions Runner** | A Windows host runner (`SCADA-VM-Runner`, label `windows:host`) that runs PowerShell CI/CD jobs from `.gitea/workflows/`. | `01_Git/GiteaRunner/` |

### Gitea structure created by the scripts

```text
SCADA-Team (organization)
└── SCADA-Members (team: alice, bob)
    ├── TimeSeries
    └── ServerScript

Leak-Detection-Team (organization)
└── LD-Members (team: carol)
    ├── PipelineA
    └── PipelineB
```

Every repository gets the same labels (`bug`, `enhancement`, `documentation`, `question`, `maintenance`) and the same milestones (`Initial Setup` → `Development` → `Testing` → `Production Deployment` → `Maintenance`).

---

## 2. Repository Layout

```text
Gitea_Setup/
├── README.md                          ← this file
├── software.json                      ← list of software to download (URL, folder, mode)
├── CreatePackageFolders.ps1           ← step 0a: create the offline package folder tree
├── Download-SCADA-Software.ps1        ← step 0b: download installers + SHA-256 manifest
├── Prepare-Python-Offline.ps1         ← step 0c: build an offline Python wheelhouse
├── 99_Checksums/SHA256SUMS.csv        ← checksums of downloaded files
├── Logs/                              ← download / preparation logs
└── 01_Git/
    ├── Gitea_Composites_Repo_CICD_Workflow_Architecture.png
    ├── Gitea/
    │   ├── SQLExpress/                ← SQL Server Express offline media
    │   ├── SSMS_Offline/              ← SSMS offline layout
    │   ├── Setup_PS/                  ← Gitea API provisioning scripts
    │   │   ├── Gitea-ConfigInfo.ps1         (shared config: URL, users, teams, repos, API helper)
    │   │   ├── Test-Token.ps1               (check the API token works)
    │   │   ├── Configure-Teams-Members.ps1  (users → orgs → teams → members)
    │   │   ├── Configure-Gitea-Repositories.ps1 (repos → team assignment)
    │   │   └── Configure-Gitea-Issue-Setup.ps1  (labels + milestones)
    │   └── TroubleShooting/           ← SQL TCP 1433 fix, SQL login script, install values
    ├── GiteaRunner/
    │   ├── config.yaml
    │   └── images/
    └── nssm-2.24/                     ← NSSM + Install-GiteaNssmService.ps1
```

---

## 3. End-to-End Process

### Step 0: Build the offline package (internet-connected PC)

```powershell
.\CreatePackageFolders.ps1        # creates 00_Documentation … 99_Checksums
.\Download-SCADA-Software.ps1     # reads software.json, downloads, writes SHA256SUMS.csv
.\Prepare-Python-Offline.ps1      # optional: offline Python wheelhouse
```

The scripts use their own folder as the package root (for example `C:\SCADA_VM_Packages`). Files that already exist are not downloaded again. Copy the whole folder to the SCADA VM, then check the files against `99_Checksums/SHA256SUMS.csv`.

> If Windows blocks the scripts, unblock them with
> `Get-ChildItem -Filter *.ps1 -Recurse | Unblock-File`.

### Step 1: SQL Server Express

1. Install SQL Server Express from `01_Git/Gitea/SQLExpress/`.
2. Run `TroubleShooting/Configure-SQLExpress-TCP1433.ps1` **as Administrator**. It enables TCP/IP, sets static port 1433, restarts the service and checks that the port is listening.
3. Enable **Mixed Mode** authentication (SQL + Windows).

### Step 2: Database and login (SSMS)

1. Install SSMS from `01_Git/Gitea/SSMS_Offline/`.
2. Edit the password in `TroubleShooting/CreateUserForInstall.sql`. Do not commit the real password.
3. Run the script. It creates the `gitea` database and the `gitea` login and user.

### Step 3: Gitea first-time install

1. Put `gitea-1.27.1-windows-4.0-amd64.exe` in its **own** folder (`01_Git/Gitea/`). Gitea creates `custom/`, `data/` and `log/` beside it.
2. Run `.\gitea-1.27.1-windows-4.0-amd64.exe web` and open `http://localhost:3000`.
3. In the install wizard, set the database to MSSQL at `127.0.0.1:1433`, with user `gitea` and database `gitea`. Keep HTTP port 3000. See `TroubleShooting/GitTeaConfig.txt` for the full list of values.
4. Create the **Gitea administrator** account (for example `gitea-admin`).

### Step 4: Run Gitea as a Windows service (NSSM)

1. Copy `nssm.exe` (win64) to `01_Git/Gitea/nssm-2.24/win64/`.
2. Set `$GiteaRoot` at the top of `Install-GiteaNssmService.ps1`.
3. Stop any Gitea process that is still running, then run the script **as Administrator**.

The script creates the `Gitea` service. The service starts automatically, restarts 5 seconds after a crash, and writes stdout and stderr to `log\`.

### Step 5: Auto-configure Gitea with the provisioning scripts

1. In Gitea, open **Profile → Settings → Applications** and generate an API token. Give it these scopes: User (Read), Admin, Organization and Repository (Read/Write). See `Test-Token.ps1` for details.
2. Edit `Setup_PS/Gitea-ConfigInfo.ps1`. Set `$GiteaUrl` and the `$Users`, `$Teams` and `$Repositories` lists.
3. Give the scripts the secrets for this PowerShell session. Do not put them in files:

   ```powershell
   $env:GITEA_ADMIN_TOKEN      = "<admin API token>"
   $env:GITEA_ISSUE_TOKEN      = "<issue API token>"     # optional, defaults to the admin token
   $env:GITEA_INITIAL_PASSWORD = "<initial user password>"
   ```

   If a variable is not set, the scripts prompt for it securely.
4. Run the scripts in this order:

   ```powershell
   cd 01_Git\Gitea\Setup_PS
   .\Test-Token.ps1                       # 1. confirm the token and admin rights
   .\Configure-Teams-Members.ps1          # 2. users → organizations → teams → members
   .\Configure-Gitea-Repositories.ps1     # 3. private repos → assign to teams
   .\Configure-Gitea-Issue-Setup.ps1      # 4. labels + milestones per repo
   ```

You can run each script again safely. It skips objects that already exist and checks the result, stopping with an error if a check fails. New users must change their password at first login.

> **Note:** Gitea **Projects** (Kanban boards) cannot be created through this
> Gitea version's API. Create them in the web UI:
> **Repository → Projects → New Project**.

### Step 6: Gitea Actions Runner (CI/CD)

The runner runs PowerShell CI/CD jobs directly on the Windows host. It uses runner name `SCADA-VM-Runner` and label `windows:host`.

**6.1 Install, configure and register.** Keep the version in the executable's filename (do not rename it to `gitea-runner.exe`). That way the installed version is visible, and two versions can sit side by side during an upgrade.

1. In Gitea, open **Admin Settings → Actions → Runners → Create new Runner** and copy the **registration token**. Treat it as a secret. Never put it in Git, in `config.yaml`, in a workflow file or in docs.
2. Run these commands:

```powershell
cd C:\GiteaRunner
.\gitea-runner-4.0.0-windows-amd64.exe --version
.\gitea-runner-4.0.0-windows-amd64.exe config generate > config.yaml

$env:GITEA_RUNNER_REGISTRATION_TOKEN = "<registration token>"   # session only
.\gitea-runner-4.0.0-windows-amd64.exe -c config.yaml register
#   Instance URL: http://localhost:3000/
#   Runner name : SCADA-VM-Runner
Remove-Item Env:GITEA_RUNNER_REGISTRATION_TOKEN
```

Relevant `config.yaml` settings:

```yaml
runner:
  file: .runner        # created automatically by 'register'. Never create it by hand or commit it.
  capacity: 1          # one job at a time
  labels:
    - "windows:host"   # run jobs directly on the Windows host
```

Keep `capacity: 1` until you know that parallel jobs won't clash over files, services, databases, ports or test data on the VM. Gitea assigns jobs to slots by itself. A workflow only needs a matching label, for example `runs-on: windows`.

**6.2 Run the runner as a Windows service (NSSM).** Do not leave a `daemon` window running.

![Gitea Actions Runner NSSM service](01_Git/GiteaRunner/images/gitea-runner-service-architecture.png)

| NSSM setting | Value |
| --- | --- |
| Service name | `GiteaRunner` |
| Path | `C:\GiteaRunner\gitea-runner-4.0.0-windows-amd64.exe` |
| Startup directory | `C:\GiteaRunner` |
| Arguments | `-c config.yaml daemon` |
| stdout / stderr | `C:\GiteaRunner\logs\gitea-runner.log` / `gitea-runner-error.log` |

```powershell
Start-Service GiteaRunner
Get-Service GiteaRunner      # Status should be Running
```

Under **Admin Settings → Actions → Runners**, `SCADA-VM-Runner` should show as **Idle** with type **Global**. If it shows **Offline**, check the service and the two log files.

![Gitea Actions Runner registered as a global runner](01_Git/GiteaRunner/images/gitea-runner-global.png)

**6.3 Sample CI/CD workflow (TimeSeries).** The repository contains `.gitea/workflows/TimeSeries-ci-cd.yaml`:

```text
Push to main (or manual workflow_dispatch)
  → Checkout → Run RunTests.ps1 ─ FAIL → stop
                                 └ SUCCESS → Deploy (copy files to C:\Demo\CI-CD-Sample\Deployed)
```

**Actions tab does not appear?** `Configure-Teams-Members.ps1` now grants the **Actions** and **Packages** units when it creates a team. A team that already existed before this change has to be fixed by hand:

1. Sign in as `gitea-admin`.
2. Open **SCADA-Team → Teams → SCADA-Members → Settings**.
3. Set **Actions** to **Write**, and check that the repository is in the team's list.

**First test.** Start the workflow by hand from **Actions → TimeSeries CI-CD**. Check each of these:

- checkout runs
- `RunTests.ps1` passes
- the `Deployed` folder is created
- the expected files are copied

Once that works, rely on pushes to `main`.

### Step 7: Verify

- [ ] SQL Server is installed and running, with TCP/IP enabled on static port 1433
- [ ] SSMS is installed and Mixed Mode is enabled
- [ ] The `gitea` database and the SQL login are created and enabled
- [ ] Gitea is installed and the administrator account is created
- [ ] The `Gitea` service is installed, set to Automatic and running
- [ ] Gitea is reachable at `http://<scada-vm>:3000`
- [ ] The scripts created and verified the users, organizations, teams, repositories, labels and milestones
- [ ] The `GiteaRunner` service is running and `SCADA-VM-Runner` is Idle
- [ ] A test workflow run is green
- [ ] No token is stored in Git, in `config.yaml` or in the environment after registration, and `.runner` is not committed

### Troubleshooting

| Symptom | Check / fix |
| --- | --- |
| Gitea cannot connect to SQL Server, or port 1433 is not listening | Run `TroubleShooting/Configure-SQLExpress-TCP1433.ps1` as Administrator. Then check the firewall and the SQL ERRORLOG. |
| SQL login fails or is disabled | Enable Mixed Mode, then run `TroubleShooting/CreateUserForInstall.sql` again (it enables and resets the login). |
| PowerShell blocks a script | Run `Get-ChildItem -Filter *.ps1 -Recurse \| Unblock-File` |
| The Gitea service does not start | Check `01_Git/Gitea/log/gitea-service-stderr.log`. Confirm `$GiteaRoot` and the exe path in the NSSM script. |
| The runner is Offline | Run `Get-Service GiteaRunner`. Check `C:\GiteaRunner\logs\gitea-runner-error.log`. |

---

## 4. Daily Developer Workflow

1. Clone the repository from Gitea, then commit and push changes.
2. Gitea stores the code and wiki changes, and starts any workflow in `.gitea/workflows/`.
3. The `SCADA-VM-Runner` runs the steps on the VM: tests, scripts and deployment.
4. Check the results in the repository's **Actions** tab. You can see the status, read the logs and download artifacts there.

### Creating an issue

Issues always belong to a **specific repository**. Gitea has no general issue area whose issues you later move into a repository, and that is true for the administrator too.

1. Sign in, then open the organization and the repository, for example `SCADA-Team/TimeSeries`.
2. Open **Issues → New Issue**.
3. Enter a title (for example *TimeSeries upload failure*) and the details.
4. Optionally add labels, a milestone, a project or an assignee. Then click **Create Issue**.

| Team | Repository | Where to find its issues |
| --- | --- | --- |
| SCADA | TimeSeries | `SCADA-Team/TimeSeries → Issues` |
| SCADA | ServerScript | `SCADA-Team/ServerScript → Issues` |
| Leak Detection | PipelineA | `Leak-Detection-Team/PipelineA → Issues` |
| Leak Detection | PipelineB | `Leak-Detection-Team/PipelineB → Issues` |

---

## 5. Security Notes

- **No secrets in Git.** API tokens, the runner registration token, SQL passwords and user passwords come from environment variables or a prompt. Never paste them into scripts or docs.
- Revoke any API token that was ever committed, and generate a new one.
- Use a strong SQL login password. Keep `CHECK_POLICY = ON`.
- `.gitignore` excludes Gitea runtime data (`data/`, `log/`, `custom/`), downloaded installers and binaries.
- Repositories and organizations are created as **private**.
