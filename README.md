# Nova Nexa

**Nova Nexa** is an automated CLI tool designed to instantly set up and manage a complete, professional **WSL2 Laravel & Full Stack Development Environment** on Windows. 

Originally based on a comprehensive step-by-step guide, Nova Nexa automates the entire process, allowing you to get your development environment up and running in minutes with a single command.

## 🚀 Features

### 1. Automated Environment Setup
Nova Nexa provides a modular, automated installation script that configures your fresh Ubuntu 24.04 WSL2 environment with:
- **Multiple PHP Versions**: 7.4, 8.1, 8.2, 8.3, 8.4 (with easy switching)
- **Database & Cache**: MySQL 8.0, Redis (optional)
- **Web Server**: Nginx with automatic virtual host configuration
- **JavaScript Ecosystem**: Node.js (via NVM)
- **Security**: Trusted local HTTPS using `mkcert`
- **Essential Tools**: Git, Composer, build-essential, curl, unzip

### 2. Powerful CLI Tool (`nexa`)
Once installed, the `nexa` command gives you an interactive REPL interface to manage your projects effortlessly:

| Command | Description |
|---|---|
| `new` | Create a new project (PHP, Laravel, React, Next.js, Vue, Express, Python, Django, Flask, FastAPI) from scratch. Auto-configures SSL, Nginx, and Windows hosts. |
| `attach` | Attach an existing folder (e.g., cloned from Git) to Nginx and generate SSL certificates instantly. |
| `del` | Completely delete a project, including its folder, Nginx config, SSL certs, and hosts entry. |
| `settings` | Settings hub — pick DNS / NRPT, Update, PHP & tools, Hosts sync drive, or Uninstall. |
| `php` | Manage PHP: list installed versions, install / remove / switch versions, install per-version extensions. |
| `tools` | Versions dashboard (PHP, nginx, MySQL, Python, Node, Composer, mkcert, dnsmasq, Docker...) with service status and actions. |
| `menu` | Command palette — fuzzy-pick a command instead of typing it (fzf). |
| `list` | Refresh the project list (home screen). |
| `clear` | Clear the screen and redraw the dashboard. |

> 💡 `nexa` opens with a neofetch-style dashboard (brand, OS/kernel/shell/uptime/CPU/RAM, project counts, NEXA version & source, dnsmasq/nginx status) followed by the project list. Command output (`new`/`attach` instructions, `del` summaries, `help`, `dns`, `update`) stays on screen instead of being wiped — use `list` or `clear` to bring the home screen back.

### 3. Utility Commands
- `phpswitch <version>`: Instantly switch the active PHP version for CLI and Composer (e.g., `phpswitch 8.2`); bare `phpswitch` opens a version picker when fzf is installed. The available versions are discovered dynamically, so a newly installed PHP version works immediately.
- `nexa > php`: version manager — `php list`, `php install [8.5]`, `php remove 8.1`, `php switch 8.3`, `php ext 8.3 [redis]`. Installs come from the packages.sury.org repo with the same standard extension set as the installer.
- `nexa > composer [version]`: manage the global Composer version — latest stable, LTS, preview, or an exact version.
- `nexa > tools`: versions dashboard + shortcuts to the PHP and Composer managers.
- `nexa > settings`: hub for DNS/NRPT, Update (version / branch / source), PHP & tools, Hosts sync drive, and Uninstall. Each concern has exactly one entry point — `dns`, `update`, `php` and `tools` also work as direct commands.

## ⚙️ Installation

> [!IMPORTANT]
> **Windows Setup Required First!**
> The install below only installs the CLI tool itself.
> Local `.test` domains **will not work** until you complete the
> [🌐 Windows Hosts Auto-Sync Setup](#-windows-hosts-auto-sync-setup) section.
> Please complete the PowerShell steps on Windows **before** creating your first project.

```bash
curl -L -o nexa.zip https://github.com/azrilsyamin/nova-nexa/archive/refs/heads/main.zip
unzip nexa.zip && cd Nova-Nexa-main
bash install.sh
```

During installation, you will be prompted:
`Do you want to perform a Full Environment Setup? (y/n)`
- Press **`y`** if this is a fresh WSL2 instance and you need PHP, MySQL, Nginx, etc. installed.
- Press **`n`** if your environment is already set up and you only want to install the `nexa` CLI tool.

### Installing from a different branch, tag, or fork
Download the zip for the branch/tag/fork you want, unzip it, and run **its** `install.sh` with the matching environment variables — the installer you run is then always the one shipped with that exact code. The variables tell the updater (`nexa > settings → Update`) to keep following the same source afterwards:

```bash
# From another branch
curl -L -o nexa.zip https://github.com/azrilsyamin/nova-nexa/archive/refs/heads/testing.zip
unzip nexa.zip && cd Nova-Nexa-testing
NEXA_BRANCH=testing bash install.sh

# Pinned to a release tag
curl -L -o nexa.zip https://github.com/azrilsyamin/nova-nexa/archive/refs/tags/v2.10.2.zip
unzip nexa.zip && cd Nova-Nexa-*
NEXA_BRANCH=v2.10.2 bash install.sh

# From a fork (branch names with "/" are supported — URL-encode them in the zip URL)
curl -L -o nexa.zip https://github.com/yourname/nova-nexa/archive/refs/heads/feature%2Fx.zip
unzip nexa.zip && cd Nova-Nexa-*
NEXA_REPO=yourname/nova-nexa NEXA_BRANCH=feature/x bash install.sh
```

The chosen source is saved to `~/.config/nexa/config.sh`, so the updater keeps following that same branch/tag/fork — it will not silently fall back to `main`. You can retarget it anytime with `nexa > update → Change source (branch / tag) & install`, or by editing the config file.

## 💻 Usage

Simply type `nexa` in your terminal to open the interactive prompt:

```bash
nexa > help
```

### Interactive pickers (fzf)

Nova Nexa uses [fzf](https://github.com/junegunn/fzf) fuzzy pickers wherever you would otherwise have to type a choice:

- **`nexa > menu`** — command palette: fuzzy-pick a command instead of typing it.
- **`del` with no arguments** — pick the site to delete from a fuzzy list.
- **`attach` with no arguments** — full TUI flow: pick an existing project folder (category follows automatically) or type a name, then optionally set mode (PHP/JS/Python), Python framework, PHP version, dev-server port, and wildcard SSL. Any setting already passed as a flag (`--php`, `--js`, `--python`, `--django`, `--flask`, `--fastapi`, `--port`, `--wildcard`, `--cat`) skips its picker; `Esc` keeps the default.
- **`new` with no arguments** — full TUI flow: type a project name, then pick the category and project type (PHP, Laravel, React, Vue, Next.js, Nuxt, Express, Python, Django, Flask, FastAPI) interactively. For JS projects it also asks which dev-server port Nginx should proxy to (framework default, or Custom). Python projects default to port 8000.
- **`new <name>` / `attach <name>` without `--cat`** — pick the category interactively.
- **`settings` hub and the `config`/`dns` sub-menus** — pick an option instead of typing its number.
- **`phpswitch` with no version** — pick the PHP version.

The installer installs `fzf` automatically (`sudo apt install fzf` to add it manually later). **fzf is optional**: without it — or when input is piped, e.g. in scripts — every picker falls back to the classic numbered/text prompt, and fully-flagged commands (`new myapp --cat=dev --laravel=11`) behave exactly as before. Press `Esc`/`Ctrl-C` in a picker to cancel.

### Creating Projects
From the `nexa` prompt, type `new`:
- `new myapp --cat=dev --laravel=11` (Laravel 11 with PHP 8.2)
- `new frontend --cat=study --react` (React + Vite)
- `new api --cat=stag --express` (Express.js)
- `new myapp --cat=dev --laravel=11 --wildcard` (multi-tenant: SSL + server_name for `*.myapp.dev.test`)
- `new frontend --cat=study --react --port=5200 --no-ssl` (plain HTTP only; run Vite on custom port 5200)
- `new myapp --cat=dev --python` (Vanilla Python, Django, Flask, or FastAPI on port 8000)
- `new myapp --cat=dev --django` (Django project on port 8000)
- `new myapp --cat=dev --flask` (Flask project on port 8000)
- `new myapp --cat=dev --fastapi` (FastAPI project on port 8000)

*Categories (`dev`, `stag`, `study`) help organize your code in `~/projects/` and determine the local domain (e.g., `myapp.dev.test`).*

### Attaching Existing Projects
If you cloned a project from GitHub:
- `attach myapp --cat=dev` (Auto-detects Laravel/PHP)
- `attach frontend --cat=dev --js --port=5173` (Attaches a Vite JS project)
- `attach myapp --cat=dev --python` (Python project on port 8000)
- `attach myapp --cat=dev --django` / `--flask` / `--fastapi` (Python framework-aware: Flask defaults to port 5000, Django/FastAPI to 8000, with tailored start instructions)
- `attach myapp --cat=dev --wildcard` (Wildcard cert — every subdomain gets valid HTTPS)
- `attach frontend --cat=dev --js --port=5200 --no-ssl` (plain HTTP; run the dev server on port 5200)

> **JS dev-server port must match.** Nginx proxies the domain to the port chosen at `new`/`attach` time (`--port`, or the TUI port picker — defaults: Vite 5173, Next/Nuxt/Express 3000). Your dev server must listen on that **same** port: set it in the app itself (e.g. `npm run dev -- --host --port 5200` for Vite, `PORT=5200 node index.js` for Express). A mismatch shows up as **502 Bad Gateway**.
>
> **Python dev-server port must match.** Python projects default to port 8000 (Flask: 5000 when attached with `--flask`). Your dev server (Django `runserver`, Flask `run`, FastAPI `uvicorn`, or vanilla Python) must listen on the same port chosen at `new`/`attach` time. Use `--port=XXXX` to override. A mismatch shows up as **502 Bad Gateway**.
>
> **HTTP + HTTPS.** By default both `http://<domain>` (port 80) and `https://<domain>` (port 443, mkcert) work — use whichever you like. Pass `--no-ssl` to `new`/`attach` for plain HTTP only (no certificate generated).

## 🌐 Windows Hosts Auto-Sync Setup

Instead of manually editing `C:\Windows\System32\drivers\etc\hosts` every time you create a project, this setup uses a PowerShell watcher that automatically syncs domain entries from WSL.

### How It Works

```
WSL (Ubuntu)                         Windows
────────────────────                 ──────────────────────────────
new / del                          Task Scheduler (runs as SYSTEM)
       │                                        │
       ▼                                        ▼
Writes to shared file      ──────►   Watcher reads every 3s
/mnt/c/wsl-hosts-sync/               Updates hosts file automatically
    pending.txt                       C:\Windows\System32\drivers\etc\hosts
```

> WSL cannot directly edit the Windows hosts file as Admin. The watcher runs as SYSTEM via Task Scheduler — no login prompt needed.

### Step 1: Create Bridge Folder

> 💡 **The Nova Nexa installer does this for you.** During installation it creates `C:\wsl-hosts-sync\first-setup\` (on the drive you choose) and stages the Windows setup scripts there — `install-nrpt-autorun.ps1`, `update-wsl-dns-nrpt.ps1`, and `rootCA.pem` — so you never have to download them manually from GitHub. The manual steps below are only needed if you are setting this up without the installer.

Open **PowerShell as Administrator** and run:

```powershell
# Change "C:" to "D:", "E:", etc. if you prefer a different drive.
New-Item -ItemType Directory -Force -Path "C:\wsl-hosts-sync"
```

> 💡 **Custom Drive:** You can use any drive (D:, E:, etc.). Use the **same drive letter** when prompted during Nova Nexa installation, or run `nexa > settings → Hosts sync drive letter` to update it later.

### Step 2: Create PowerShell Watcher Script

> ⚠️ Windows Task Scheduler minimum interval is 1 minute. We use a `while ($true)` loop with `Start-Sleep -Seconds 3` — the task starts once on boot, then the script loops forever.
>
> 💡 **Nova Nexa v1.1+:** The watcher also handles `NRPT <ip>` lines in `pending.txt` to keep the wildcard DNS rules pointed at the current WSL IP after `wsl --shutdown` (without a Windows logoff). The `NRPT` block below is required for wildcard subdomain support (see [Wildcard DNS](#-wildcard-dns-dnsmasq--nrpt--unlimited-subdomains)).

```powershell
$script = @'
while ($true) {
    $pendingFile = "C:\wsl-hosts-sync\pending.txt"
    $hostsFile   = "C:\Windows\System32\drivers\etc\hosts"
    $logFile     = "C:\wsl-hosts-sync\sync.log"

    function Write-Log {
        param($msg)
        $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
        "$timestamp - $msg" | Add-Content -Path $logFile
    }

    if (Test-Path $pendingFile) {
        $lines = Get-Content $pendingFile -ErrorAction SilentlyContinue
        if ($lines) {
            $hostsContent = Get-Content $hostsFile

            foreach ($line in $lines) {
                $line = $line.Trim()
                if ($line -eq "") { continue }

                $parts  = $line -split "\s+"
                $action = $parts[0]
                $domain = $parts[1]
                $ip     = if ($parts[2]) { $parts[2] } else { "127.0.0.1" }

                if ($action -eq "ADD") {
                    $exists = $hostsContent | Where-Object { $_ -match "^\s*[\d.]+\s+$domain\s*$" }
                    if (-not $exists) {
                        Add-Content -Path $hostsFile -Value "$ip $domain"
                        Write-Log "ADDED: $ip $domain"
                    } else {
                        Write-Log "SKIP (already exists): $domain"
                    }
                }
                elseif ($action -eq "REMOVE") {
                    $newContent = $hostsContent | Where-Object { $_ -notmatch "^\s*[\d.]+\s+$domain\s*$" }
                    Set-Content -Path $hostsFile -Value $newContent
                    $hostsContent = $newContent
                    Write-Log "REMOVED: $domain"
                }
                elseif ($action -eq "NRPT") {
                    $newIp = $parts[1]
                    foreach ($ns in @(".dev.test", ".stag.test", ".study.test")) {
                        Get-DnsClientNrptRule -ErrorAction SilentlyContinue |
                            Where-Object { $_.Namespace -eq $ns } |
                            Remove-DnsClientNrptRule -Force -ErrorAction SilentlyContinue
                        Add-DnsClientNrptRule -Namespace $ns -NameServers $newIp | Out-Null
                    }
                    ipconfig /flushdns | Out-Null
                    Write-Log "NRPT refreshed -> $newIp"
                }
            }
            Remove-Item $pendingFile -Force
            Write-Log "Sync complete"
        }
    }
    Start-Sleep -Seconds 3
}
'@

$script | Out-File -FilePath "C:\wsl-hosts-sync\watcher.ps1" -Encoding UTF8
Write-Host "Watcher script created!" -ForegroundColor Green
```

### Step 3: Register Scheduled Task

```powershell
$action = New-ScheduledTaskAction `
    -Execute "PowerShell.exe" `
    -Argument "-NonInteractive -WindowStyle Hidden -ExecutionPolicy Bypass -File C:\wsl-hosts-sync\watcher.ps1"

$trigger = New-ScheduledTaskTrigger -AtStartup

$settings = New-ScheduledTaskSettingsSet `
    -ExecutionTimeLimit (New-TimeSpan -Hours 0) `
    -RestartCount 99 `
    -RestartInterval (New-TimeSpan -Minutes 1) `
    -MultipleInstances IgnoreNew

$principal = New-ScheduledTaskPrincipal `
    -UserId "SYSTEM" `
    -LogonType ServiceAccount `
    -RunLevel Highest

Register-ScheduledTask `
    -TaskName "WSL-Hosts-Sync" `
    -Action $action `
    -Trigger $trigger `
    -Settings $settings `
    -Principal $principal `
    -Description "Auto sync WSL domains to Windows hosts file" `
    -Force

Write-Host "Task registered!" -ForegroundColor Green
```

### Step 4: Start Watcher Now (No Reboot Needed)

```powershell
Start-ScheduledTask -TaskName "WSL-Hosts-Sync"
Write-Host "Watcher is running!" -ForegroundColor Cyan
```

### Step 5: Test the Bridge

```powershell
"ADD test-bridge.test 127.0.0.1" | Out-File "C:\wsl-hosts-sync\pending.txt" -Encoding UTF8
Start-Sleep -Seconds 5
Get-Content "C:\Windows\System32\drivers\etc\hosts" | Select-String "test-bridge"
```

You should see: `127.0.0.1 test-bridge.test`. Clean up:

```powershell
"REMOVE test-bridge.test" | Out-File "C:\wsl-hosts-sync\pending.txt" -Encoding UTF8
```

### Step 6: Trust the mkcert Root CA (one-time — required for HTTPS)

Nova Nexa generates local HTTPS certificates with [mkcert](https://github.com/FiloSottile/mkcert). For Windows browsers to trust them, the mkcert root CA must be trusted on Windows. The installer already copies `rootCA.pem` from WSL into `C:\wsl-hosts-sync\first-setup\rootCA.pem` — you only need to run this **once**, in **PowerShell as Administrator**:

```powershell
certutil -addstore -f "ROOT" "C:\wsl-hosts-sync\first-setup\rootCA.pem"
```

> Use your actual drive letter if you chose a different one. `install-nrpt-autorun.ps1` also prints this command when it finds `rootCA.pem` staged next to it.
>
> **Firefox** does not always use the Windows certificate store: either enable `security.enterprise_roots.enabled` in `about:config`, or import the same `rootCA.pem` via *Settings → Privacy & Security → Certificates → Import*.

---

## 🌐 Wildcard DNS (dnsmasq + NRPT) — unlimited subdomains

The Windows hosts file does not support wildcards. Nova Nexa v1.1+ adds
dnsmasq inside WSL + NRPT rules in Windows so that EVERY subdomain
(`sub.myapp.dev.test`, `seller.myapp.dev.test`, `anything.study.test` …)
resolves automatically to `127.0.0.1`.

```
Browser (Windows)
  │ query DNS: seller.myapp.dev.test
  ▼
Windows DNS client ──(NRPT rule: .dev.test → WSL IP)──► dnsmasq inside WSL
  │                                                           │ wildcard
  │ ◄────────────────── 127.0.0.1 ───────────────────────────┘
  ▼
Browser connects to 127.0.0.1:443
  ▼
WSL2 localhost forwarding (default NAT mode)
  ▼
nginx (server_name *.myapp.dev.test) → PHP-FPM / proxy
```

### Why this design is robust
- **Failure isolation:** If WSL/dnsmasq dies, only `.test` domains fail. The internet and other DNS (AdGuard) keep working.
- **Adapter-independent:** NRPT is a global policy — Wi-Fi, Ethernet, Tailscale all work.
- **Zero port 53 conflict:** Nothing needs port 53 in Windows. WSL's own forwarder (10.255.255.254) is excluded via `except-interface=lo`.
- **Auto after reboot:** WSL IP changes → NRPT refresh is queued by a bashrc hook on the next WSL terminal open.

### WSL side (automatic — installed by `nexa` installer)
The `nexa` installer runs `script/11_dnsmasq.sh` automatically during Full Environment Setup, which:
1. Installs dnsmasq and writes `/etc/dnsmasq.d/nexa.conf` with wildcard `address=` entries.
2. Disables the systemd-resolved stub listener (free port 53 on loopback).
3. Starts dnsmasq with `except-interface=lo` + `bind-dynamic` (the only config combination that works reliably).

### Windows side (one-time setup)

The installer already staged the PowerShell scripts in `C:\wsl-hosts-sync\first-setup\` — **no manual download from GitHub needed**. Open PowerShell as Administrator and run the installer script from that folder:

```powershell
powershell -ExecutionPolicy Bypass -File C:\wsl-hosts-sync\first-setup\install-nrpt-autorun.ps1
```

(Use your actual drive letter if you chose a different one during installation.)

How it works:

```
C:\wsl-hosts-sync\first-setup\            C:\ProgramData\nexa-dns\
├── install-nrpt-autorun.ps1      ──┐
├── update-wsl-dns-nrpt.ps1       ──┼──► update-wsl-dns-nrpt.ps1
└── rootCA.pem                       │    (copied by install-nrpt-autorun.ps1,
                                     ┘     which looks for the worker script
    (trust once via certutil —             in its own folder, then first-setup\;
     see Step 6)                           rootCA.pem stays in first-setup\)
                                              ▲
                              Scheduled Task 'Nexa WSL DNS NRPT Sync'
                              (runs the ProgramData copy at every logon)
```

This registers a Scheduled Task (`Nexa WSL DNS NRPT Sync`) that runs at every logon, re-pointing `.dev.test` / `.stag.test` / `.study.test` at the current WSL IP. Run it once now to activate immediately:

```powershell
Start-ScheduledTask -TaskName 'Nexa WSL DNS NRPT Sync'
```

> `settings → Update` refreshes the `first-setup` scripts automatically — re-run the installer script above (as Administrator) whenever it reports the NRPT worker changed. Trust the SSL root CA once as described in [Step 6](#step-6-trust-the-mkcert-root-ca-one-time--required-for-https).

### Verify (IMPORTANT: use Resolve-DnsName / ping, NOT nslookup)
`nslookup` queries the DNS adapter directly, **bypassing NRPT**, and will falsely report failure. Use `Resolve-DnsName` or `ping`:

```powershell
Resolve-DnsName admin-demo.myapp.dev.test   # → 127.0.0.1
Resolve-DnsName anything.study.test              # → 127.0.0.1
ping school.stag.test                         # → 127.0.0.1
```

If the browser fails while `Resolve-DnsName` works: disable "Secure DNS / DNS over HTTPS" in the browser (it bypasses NRPT), and open an incognito tab (browser DNS cache).

### Wildcard SSL
For projects with subdomains (e.g. multi-tenant apps), pass `--wildcard` to `new` or `attach`:

```bash
nexa > new myapp --cat=dev --laravel=11 --wildcard
```

This generates a single mkcert certificate covering both `myapp.dev.test` and `*.myapp.dev.test`, and adds `*.myapp.dev.test` to the nginx `server_name`. Every first-level subdomain now has valid HTTPS — provided the mkcert root CA is trusted on Windows (one-time setup: [Step 6](#step-6-trust-the-mkcert-root-ca-one-time--required-for-https)).

> **nginx limitation:** `*.example.com` in `server_name` matches only one subdomain level (`a.example.com` yes, `a.b.example.com` no). For deeper nesting, use separate server blocks — outside v2.10.2 scope.

### Manual refresh (`nexa > settings → DNS / NRPT status & refresh`)
If `.test` domains stop resolving (e.g. after `wsl --shutdown` without logging out of Windows), run:

```bash
nexa > settings
# then pick: DNS / NRPT status & refresh
```

Opening DNS/NRPT from settings shows dnsmasq status, current vs last-synced WSL IP, and lets you queue a manual NRPT refresh that the Windows watcher applies in ~3 seconds. The DNS menu can also test wildcard resolution on the WSL side (`probe.dev.test` against dnsmasq) and view the generated `/etc/dnsmasq.d/nexa.conf`.

---

## 📁 Project Structure & Categories

Projects are organised by category under `~/projects/` — a symlink to the real tree at `/var/www/projects/`, so Nginx/PHP-FPM (`www-data`) can always reach the files even when your home directory is `750`:

```
/var/www/projects/          (real directory; ~/projects links here)
├── dev/        → active development projects
├── stag/       → staging / pre-production
└── study/      → learning & experiments
```

> **Upgrading from an older install?** If `~/projects` is an existing real directory, updating (or the next `new`/`attach`/`del`) moves it to `/var/www/projects` and replaces it with the symlink. Existing sites still point at the old web-root path in their Nginx config — for each site, run `del <domain> --keep` then `attach <name> --cat=<cat>` to regenerate it with the new `/var/www/...` root. Your files are kept (`--keep`); nothing is deleted.

The category is embedded in the `.test` domain, so projects across categories never clash:

| Category | Path | Domain |
|---|---|---|
| `dev` | `~/projects/dev/<name>` | `<name>.dev.test` |
| `stag` | `~/projects/stag/<name>` | `<name>.stag.test` |
| `study` | `~/projects/study/<name>` | `<name>.study.test` |

---
*Built to simplify WSL2 development workflows.*

## 🤝 Contributing

Contributions are welcome! Whether it's reporting a bug, suggesting a new feature, or submitting a pull request, your help is appreciated.

1. Fork the Project
2. Create your Feature Branch (`git checkout -b feature/AmazingFeature`)
3. Commit your Changes (`git commit -m 'Add some AmazingFeature'`)
4. Push to the Branch (`git push origin feature/AmazingFeature`)
5. Open a Pull Request

## 📄 License

Distributed under the MIT License. See [`LICENSE`](LICENSE) for more information.
