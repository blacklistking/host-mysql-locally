# Portable MySQL + playit.gg Tunnel Kit for AppSheet

> A zero-dependency, Docker-based MySQL setup with a permanent public TCP address -- solving the broken-tunnel problem that plagues every self-hosted database workflow with AppSheet.

---

## The Problem

Self-hosted databases and cloud-native SaaS platforms like Google AppSheet exist in fundamentally different network universes. AppSheet needs a **stable, publicly reachable MySQL endpoint**. Most developers hit the same wall:

| Approach | Why It Fails |
|---|---|
| **ngrok (free tier)** | Every restart assigns a new port. AppSheet connection config breaks. You fix it manually, restart Docker, it breaks again. Repeat. |
| **Cloudflare Tunnel** | Requires installing `cloudflared` on the *connecting* side -- impossible when the connector is Google's infrastructure. |
| **Cloud-hosted MySQL** | Works, but costs $7-15/month minimum for what amounts to a dev/prototype database. |

The root cause is the same: **no free tool provides a permanent TCP address that survives restarts without host-side agent dependencies.**

---

## The Solution

This kit pairs **MySQL 8.0** with **playit.gg** inside a single `docker-compose.yml`. playit.gg provides a free, permanent TCP tunnel address that never changes -- even across container restarts, host reboots, or machine migrations.

One command to start:

```bash
docker compose up -d
```

One permanent address to configure in AppSheet. Done.

---

## Architecture

```
+-------------------------------------------------------------------+
|                        HOST MACHINE                               |
|                   (Windows / Linux / macOS)                       |
|                                                                   |
|  +-------------------------------------------------------------+ |
|  |              Docker Compose (bridge network)                 | |
|  |                                                              | |
|  |  +-------------------+        +------------------------+    | |
|  |  |   mysql_appsheet  |        |     playit_agent       |    | |
|  |  |   MySQL 8.0       | 3306   |     playit.gg agent    |    | |
|  |  |                   |<-------+                        |    | |
|  |  |  - utf8mb4        | (internal only)                 |    | |
|  |  |  - slow query log |        |  Outbound connection   |    | |
|  |  |  - 50 max conns   |        |  to playit.gg relay    |    | |
|  |  +-------------------+        +----------+-------------+    | |
|  |         |                                |                   | |
|  |    [mysql_data]                     [./playit/]              | |
|  |    Docker volume                    Bind mount               | |
|  |    (DB persistence)                 (tunnel identity)        | |
|  +-------------------------------------------------------------+ |
|                                                                   |
|  NO PORTS EXPOSED TO HOST                                         |
+-------------------------------------------------------------------+
          |
          | (outbound only -- no inbound firewall rules needed)
          v
+-------------------------------------------------------------------+
|                    playit.gg Relay Network                         |
|                                                                   |
|   Permanent address: tunnel-xxxx.playit.gg:12345                  |
|   Protocol: TCP                                                   |
|   Persistence: address survives restarts indefinitely             |
+-------------------------------------------------------------------+
          |
          v
+-------------------------------------------------------------------+
|                Google AppSheet / Any SaaS Client                  |
|                                                                   |
|   Connects to: tunnel-xxxx.playit.gg:12345                       |
|   Credentials: appsheet_user (least-privilege)                    |
|   Permissions: SELECT, INSERT, UPDATE, DELETE only                |
+-------------------------------------------------------------------+
```

**Key architectural decision**: MySQL has no `ports:` mapping in `docker-compose.yml`. It is invisible to the host network and the public internet. The *only* path to reach it is through the playit tunnel, which runs inside the same Docker bridge network.

---

## Technical Decisions

### Why playit.gg over ngrok or Cloudflare Tunnel

| Criteria | ngrok (free) | Cloudflare Tunnel | playit.gg |
|---|---|---|---|
| Permanent address | No -- port changes on restart | Yes | Yes |
| Free tier | Limited | Free | Free |
| TCP support | Yes | HTTP only (without WARP) | Yes |
| Host dependencies | ngrok binary | cloudflared on both ends | Docker container only |
| AppSheet compatible | Breaks on restart | Cannot install agent | Works out of the box |

playit.gg was designed for game server hosting, which means its TCP tunneling is a first-class feature, not an afterthought. The permanent address assignment is exactly what a database connection requires.

### Why MySQL is NOT exposed to the host

```yaml
# docker-compose.yml -- note the absence of "ports:"
services:
  mysql:
    image: mysql:8.0
    networks:
      - internal
    # NO ports: section -- intentional
```

This is a deliberate security decision:

1. **Reduced attack surface** -- No local port means no accidental exposure if the host firewall is misconfigured.
2. **Single entry point** -- All access flows through the playit tunnel, which is auditable and revocable from the playit.gg dashboard.
3. **No port conflicts** -- If the developer runs another MySQL instance locally on 3306, there is no collision.

### Least-privilege database user

```sql
GRANT SELECT, INSERT, UPDATE, DELETE
  ON `appsheet_db`.*
  TO 'appsheet_user'@'%';
```

The AppSheet user cannot `CREATE`, `DROP`, `ALTER`, or perform any administrative operations. Even if the tunnel credentials are compromised, the damage is bounded to data manipulation within a single database -- no schema destruction, no privilege escalation.

### Portability via bind-mounted tunnel identity

```yaml
volumes:
  - ./playit:/data    # tunnel identity persists here
```

The `playit/` directory holds the agent's identity files. Moving this kit to a new machine is:

1. Copy the entire folder (including `playit/`)
2. Run `docker compose up -d`

The same tunnel address continues working because the agent identity travels with the project. This is documented in `.gitignore` -- the identity files are excluded from version control but preserved locally.

### MySQL tuning for the use case

```ini
[mysqld]
character-set-server  = utf8mb4          # full Unicode support
max_connections       = 50               # right-sized for AppSheet + dev use
slow_query_log        = 1                # diagnose AppSheet query performance
long_query_time       = 2                # flag queries over 2 seconds
default_authentication_plugin = mysql_native_password  # broadest client compatibility
```

These are intentional choices for a dev/prototype database accessed by a SaaS platform, not a production OLTP workload. The slow query log is particularly valuable because AppSheet generates queries that developers do not write directly -- having visibility into their performance is essential for debugging.

---

## File Structure

```
project-root/
├── .env.example            # Credential template (checked in)
├── .env                    # Actual credentials (gitignored)
├── .gitignore              # Excludes .env and playit identity files
├── docker-compose.yml      # MySQL 8.0 + playit-agent, bridge network
├── setup.bat               # Windows one-click setup
├── setup.sh                # Linux/macOS one-click setup
├── playit/                 # Tunnel identity (bind-mounted, gitignored internals)
│   └── .gitkeep
└── mysql/
    ├── conf.d/
    │   └── custom.cnf      # MySQL tuning (utf8mb4, slow query log, 50 conns)
    └── init/
        └── 01-init.sql     # DB + user + sample schema (runs once on first start)
```

---

## Outcomes and Impact

**For developers and no-code builders**, this kit eliminates the most frustrating part of connecting AppSheet to a self-hosted database: the tunnel configuration that breaks every time you restart your machine.

**What changes with this approach:**

- **Setup time**: From hours of tunnel debugging to a single `docker compose up -d` command
- **Reliability**: Tunnel address persists indefinitely -- zero manual reconfiguration after restarts
- **Cost**: $0/month (playit.gg free tier, Docker on existing hardware)
- **Security**: MySQL never touches the host network; AppSheet user has minimal privileges
- **Portability**: Copy the folder to a new machine, run one command, same tunnel address works

**Who this is for:**

- Developers prototyping AppSheet apps who do not want to pay for a cloud database
- No-code builders who need a real MySQL backend but lack infrastructure experience
- Teams evaluating AppSheet integrations before committing to managed database services
- Anyone tired of re-entering connection details after every ngrok restart

---

## Adapting for Other Use Cases

This pattern is not AppSheet-specific. The same architecture works for any SaaS platform that needs a direct TCP connection to a self-hosted service:

- **Retool / Appsmith** connecting to a local PostgreSQL (swap `mysql:8.0` for `postgres:16`)
- **Metabase** connecting to a data warehouse behind a NAT
- **Any webhook receiver** that needs a permanent TCP endpoint
- **Game servers** (playit.gg's original use case) that need stable addresses for player connections

The only changes needed: swap the database image, adjust the init script, and update the `.env` template.
