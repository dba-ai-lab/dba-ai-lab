# Oracle AI Lab – install guide

Oracle AI Database 26ai Free in Docker, Ollama for local models, VS Code for SQL. Everything on `localhost`.

Blog post: [I Let an AI Agent Build My Oracle AI Lab. One Prompt](https://www.dba-ai-lab.com/2026/11/local-oracle-ai-lab-one-prompt.html) · Video: https://youtu.be/Ipwa1IFQCw0

| File | What |
|---|---|
| `docker-compose.yml` | Oracle Free container, port 1521 on 127.0.0.1 only, 3 GB RAM cap |
| `init/` | Runs once at first start: lab user grants, Ollama network ACL, demo vector tables |
| `sql/smoke-test.sql` | Version, container and a `VECTOR_DISTANCE` query to prove it works |
| `PROMPT.md` | The prompt for an AI agent to build all of this |

Quick start (after Docker Desktop is running). Run it in **your own** terminal, not in the agent's,
and take the passwords from your password manager. The input is hidden:

```powershell
$env:ORACLE_PASSWORD   = [Net.NetworkCredential]::new('', (Read-Host 'SYS/SYSTEM password' -AsSecureString)).Password
$env:APP_USER_PASSWORD = [Net.NetworkCredential]::new('', (Read-Host 'lab user password'   -AsSecureString)).Password
docker compose up -d
docker compose logs -f oracle  # wait for DATABASE IS READY TO USE!
```

The variables live only in that terminal window and disappear when you close it.
The passwords are only used the first time the database is created. Day to day you don't need them:
`docker stop oracle-free` / `docker start oracle-free`.

Why not a `.env` file? Compose would read one, and most tutorials use one. But an AI agent runs as you,
so it can read any file you can, a password file included. Keep the agent away from credentials.

Password rules for this lab: letters, digits and underscore only, start with a letter, 8 to 30 characters.
Characters like `$ " ' \ @ / # & ! % ; =` or spaces break the container scripts or connection strings.

The steps below do the whole setup by hand, from an empty laptop.

Target laptop: Windows 11, Intel i5, 16 GB RAM, no GPU.
Run each step yourself, in order. Each step starts with a check: skip the step if the check already passes.

Memory budget: ~4–5 GB Windows, 6 GB WSL2 + Docker (Oracle), 3–4 GB Ollama.
No GPU → small 3–4B CPU models only.

Security rules for the whole lab:
- Install only from official sources (winget, Microsoft, Docker, Oracle, Ollama).
- Oracle (1521) and Ollama (11434) listen on **localhost only**. Nothing is exposed to the network.
- No password files. You set the passwords in your own terminal; the agent never creates, reads or stores them.
  Never paste them into chat, notes or screenshots.

Legend: **Change** = modifies your PC · **Admin** = needs an elevated terminal · **Reboot** = needs a restart.


---

## Step 1 – Check virtualization (Intel VT-x)
Change: no

Task Manager → Performance → CPU → **Virtualization: Enabled**.
Or:
```powershell
systeminfo | Select-String "Virtualization|Hyper-V"
```
If it is disabled, turn on Intel VT-x / "Intel Virtualization Technology" in the BIOS/UEFI.

## Step 2 – Install WSL2
Change: yes · Admin · Reboot

Check:
```powershell
wsl --status
```
Install (if missing):
```powershell
wsl --install --no-distribution
```
Restart Windows afterwards. Docker Desktop brings its own WSL distribution, so no Ubuntu is needed.

## Step 3 – Limit WSL2 memory
Change: yes (creates one file in your user folder)

Check:
```powershell
Get-Content "$env:USERPROFILE\.wslconfig"
```
Create / replace:
```powershell
@"
[wsl2]
memory=6GB
swap=2GB
"@ | Set-Content -Encoding ascii "$env:USERPROFILE\.wslconfig"
```
```powershell
wsl --shutdown
```

## Step 4 – Install Docker Desktop (WSL2 backend)
Change: yes · Admin · licence acceptance (Docker Subscription Service Agreement, free for personal use)

Check:
```powershell
docker --version
```
Install:
```powershell
winget install -e --id Docker.DockerDesktop
```
Then in Docker Desktop:
- Settings → General → **Use the WSL 2 based engine** = on
- Settings → General → **Start Docker Desktop when you sign in** = on (auto-start)

## Step 5 – Oracle Database Free (AI Vector Search included)
Change: yes (creates `C:\lab\oracle`, downloads the image ~4 GB, creates a Docker volume)

Image: `gvenzl/oracle-free:23.26.3` (Oracle AI Database 26ai Free, community image by Gerald Venzl of Oracle).

Check:
```powershell
docker ps -a --filter name=oracle-free
```

### 5a – Folder
Copy `docker-compose.yml` and the `init/` folder from this repo to `C:\lab\oracle`.

### 5b – Passwords (your own terminal, hidden input, no file)
```powershell
Set-Location C:\lab\oracle
$env:ORACLE_PASSWORD   = [Net.NetworkCredential]::new('', (Read-Host 'SYS/SYSTEM password' -AsSecureString)).Password
$env:APP_USER_PASSWORD = [Net.NetworkCredential]::new('', (Read-Host 'lab user password'   -AsSecureString)).Password
```

### 5c – Start and wait
```powershell
docker compose up -d
docker compose logs -f oracle   # wait for: DATABASE IS READY TO USE!  (Ctrl+C to stop following)
```

On this first start the image creates the user `lab` in FREEPDB1, and the scripts in `init/` run once as SYS:
they grant `lab` what it needs and add a network ACL, so `lab` may call Ollama (and only Ollama,
`host.docker.internal` port 11434) from inside the database. Without that ACL the embedding query
in step 8 fails with ORA-24247.

## Step 6 – Ollama + models
Change: yes · licence: MIT

Check:
```powershell
ollama --version; ollama list
```
Install:
```powershell
winget install -e --id Ollama.Ollama
```
Keep only one model in memory at a time (user environment variable):
```powershell
setx OLLAMA_MAX_LOADED_MODELS 1
```
Quit Ollama from the tray and start it again, then pull the models:
```powershell
ollama pull qwen3:4b
ollama pull nomic-embed-text
```
Ollama listens on `127.0.0.1:11434` by default. Do **not** set `OLLAMA_HOST=0.0.0.0` – Docker Desktop
already forwards `host.docker.internal` to Windows loopback.
Auto-start: the Ollama installer adds itself to Startup (check Settings → Apps → Startup).

## Step 7 – VS Code + Oracle SQL Developer extension
Change: yes

Check:
```powershell
code --list-extensions | Select-String -SimpleMatch -Pattern "Oracle.sql-developer"
```
Install (VS Code itself: `winget install -e --id Microsoft.VisualStudioCode` if missing):
```powershell
code --install-extension Oracle.sql-developer
```
The extension bundles SQLcl and a JDK. Create two connections (SQL Developer view → + ):

| Name       | User   | Host      | Port | Service name |
|------------|--------|-----------|------|--------------|
| lab-system | system | localhost | 1521 | FREEPDB1     |
| lab-app    | lab    | localhost | 1521 | FREEPDB1     |

Type the passwords from your password manager into the password field yourself; choose "save password" only if you accept it being stored in VS Code's secret storage.

## Step 8 – End-to-end verification
Change: no (read-only queries)

1. **Database login + vector distance** (in VS Code, connection `lab-app`):
   ```sql
   SELECT banner_full FROM v$version;
   SELECT VECTOR_DISTANCE(TO_VECTOR('[1,2,3]'), TO_VECTOR('[1,2,4]'), COSINE) AS dist FROM dual;
   ```
2. **Embedding from Ollama** (PowerShell) – expect `768`:
   ```powershell
   $r = Invoke-RestMethod http://localhost:11434/api/embed -Method Post -ContentType application/json `
        -Body '{"model":"nomic-embed-text","input":"hello oracle"}'
   $r.embeddings[0].Count
   ```
3. **Embedding generated in SQL inside the database** (connection `lab-app`) – expect `768`:
   ```sql
   SELECT VECTOR_DIMENSION_COUNT(
            DBMS_VECTOR.UTL_TO_EMBEDDING('hello oracle',
              JSON('{"provider":"ollama","host":"local",
                     "url":"http://host.docker.internal:11434/api/embeddings",
                     "model":"nomic-embed-text"}'))) AS dims
   FROM dual;
   ```
4. **Localhost-only check** – both lines must show `127.0.0.1`, never `0.0.0.0`:
   ```powershell
   Get-NetTCPConnection -State Listen -LocalPort 1521,11434 | Select-Object LocalAddress,LocalPort
   ```

---

## Summary

| # | Step | Changes PC | Needs you |
|---|------|-----------|-----------|
| 1 | Virtualization check | no | BIOS only if disabled |
| 2 | WSL2 | yes | admin + reboot |
| 3 | .wslconfig 6 GB / 2 GB swap | yes | – |
| 4 | Docker Desktop | yes | admin + licence + auto-start toggle |
| 5 | Oracle Free container + `lab` user | yes | wait for "READY" |
| 6 | Ollama + qwen3:4b + nomic-embed-text | yes | restart Ollama after setx |
| 7 | VS Code extension + 2 connections | yes | type passwords |
| 8 | Verification | no | – |

## Stop / disable / remove

- Stop / start Oracle (data is kept, no passwords needed): `docker stop oracle-free` / `docker start oracle-free`
- Disable Oracle auto-start: `docker update --restart=no oracle-free`
- Remove Oracle **and its data**: `docker rm -f oracle-free; docker volume rm oracle-free-data`
- Docker auto-start: Docker Desktop → Settings → General → untick "Start Docker Desktop when you sign in"
- Ollama auto-start: Settings → Apps → Startup → Ollama off; uninstall with `winget uninstall Ollama.Ollama`
- WSL memory limit: delete `%USERPROFILE%\.wslconfig`, then `wsl --shutdown`
