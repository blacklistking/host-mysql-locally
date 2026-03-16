# MySQL + playit.gg Tunnel Kit for AppSheet

Portable self-hosted MySQL accessible from AppSheet (or any app) via a **permanent public TCP address** — no dynamic ports, no cloud account required beyond a free [playit.gg](https://playit.gg) account.

## Why playit.gg?
| Option | Problem |
|---|---|
| ngrok free | Port changes on every restart → AppSheet config breaks |
| Cloudflare Tunnel | Requires `cloudflared` on AppSheet's servers → impossible |
| **playit.gg** | Free · permanent TCP address · works everywhere Docker runs ✓ |

---

## Prerequisites

- **Docker Desktop** — [https://www.docker.com/products/docker-desktop](https://www.docker.com/products/docker-desktop)
  (Linux: `docker` + `docker compose` plugin)
- A free account at [https://playit.gg](https://playit.gg)
- This folder (copy it to any machine — that's all)

---

## Quick start

### 1 — Copy this folder to your computer

```
git clone <repo-url>   # or just copy the folder
cd mysql
```

### 2 — Edit `.env`

```bat
# Windows
copy .env.example .env
notepad .env

# Linux / macOS
cp .env.example .env
nano .env
```

Set these four values:

```env
MYSQL_ROOT_PASSWORD=a_strong_root_password
MYSQL_DATABASE=appsheet_db
MYSQL_USER=appsheet_user
MYSQL_PASSWORD=a_strong_user_password
PLAYIT_SECRET_KEY=paste_your_key_here   # see step 3
```

### 3 — Get your playit.gg secret key

1. Sign in at [https://playit.gg](https://playit.gg)
2. **Account → Agents → Add Agent**
3. Copy the **Secret Key** and paste it into `.env` as `PLAYIT_SECRET_KEY`

### 4 — Start the stack

**Windows:**
```bat
setup.bat
```

**Linux / macOS:**
```bash
bash setup.sh
```

Or manually:
```bash
docker compose up -d
```

### 5 — Create the TCP tunnel in playit.gg

1. Go to **playit.gg → Tunnels → Add Tunnel**
2. Protocol: **TCP**
3. Internal address: `mysql` · Port: `3306`
4. Click **Create** — note the assigned public address, e.g.:
   ```
   tunnel-xxxx.playit.gg : 12345
   ```

> The tunnel address is **permanent** — it won't change on restart.

### 6 — Connect AppSheet

In **AppSheet → Data → + New Data Source → Cloud Database (MySQL)**:

| Field | Value |
|---|---|
| Host | `tunnel-xxxx.playit.gg` |
| Port | `12345` (the port playit.gg assigned) |
| Database | value of `MYSQL_DATABASE` in your `.env` |
| Username | value of `MYSQL_USER` |
| Password | value of `MYSQL_PASSWORD` |

---

## Verify everything is working

```bash
docker compose ps && docker compose logs mysql --tail=5 && docker compose logs playit --tail=5
```

Expected output:
- `mysql_appsheet` → `Up` / `healthy`
- `playit_agent` → `Up`
- MySQL logs: `ready for connections`
- playit logs: `tunnel connected` (or similar)

---

## Moving this to a new machine

1. Copy the **entire folder** (including `playit/` — it holds the tunnel identity)
2. Install Docker Desktop on the new machine
3. `docker compose up -d`

The same tunnel address continues to work because the playit agent config in `playit/` is preserved.

---

## Folder structure

```
mysql/
├── .env.example          # Template — fill in and save as .env
├── .env                  # Your credentials (gitignored)
├── .gitignore
├── docker-compose.yml    # MySQL 8.0 + playit-agent
├── setup.bat             # Windows one-click setup
├── setup.sh              # Linux/macOS one-click setup
├── playit/               # playit-agent tunnel state (volume-mounted)
└── mysql/
    ├── conf.d/
    │   └── custom.cnf    # utf8mb4, 50 max_connections, slow query log
    └── init/
        └── 01-init.sql   # DB + appsheet_user + sample contacts table
```

---

## Security notes

- MySQL is **not** exposed to the host (`ports:` is intentionally absent in `docker-compose.yml`). Only playit-agent can reach it.
- `appsheet_user` has only `SELECT, INSERT, UPDATE, DELETE` — no `DROP`, `CREATE`, or admin rights.
- Never commit `.env` — it is listed in `.gitignore`.
