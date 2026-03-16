# Case Study: Eliminating Tunnel Fragility for Self-Hosted Databases with SaaS Platforms

## Context

Google AppSheet allows users to build applications on top of cloud databases, including MySQL. For developers and no-code builders who want to use a self-hosted MySQL instance -- whether for cost, data sovereignty, or prototyping -- the database must be reachable from Google's infrastructure over the public internet.

This creates a fundamental networking challenge: exposing a local database through a NAT or firewall to a cloud service that expects a stable, permanent connection endpoint.

## Problem Statement

The standard tools for TCP tunneling each fail in this specific use case:

**ngrok (free tier)**: Assigns a random port on every restart. The database remains accessible, but the connection string changes. AppSheet stores the host and port in its data source configuration. Every ngrok restart requires manually updating the AppSheet connection settings, testing the connection, and often debugging why the first attempt fails. For a development workflow where Docker restarts are frequent, this creates an unsustainable cycle of reconfiguration.

**Cloudflare Tunnel**: Provides permanent addresses and is free, but requires the `cloudflared` agent to run on both the origin server (the developer's machine) and the client side. When the client is Google AppSheet -- infrastructure the developer does not control -- installing an agent is impossible. Cloudflare Tunnel is designed for HTTP services behind Cloudflare's proxy, not raw TCP connections to third-party SaaS platforms.

**Cloud-hosted MySQL (RDS, PlanetScale, etc.)**: Eliminates the tunneling problem entirely, but introduces a monthly cost of $7-15+ for what might be a prototype or development database. For builders evaluating AppSheet or running small-scale projects, this cost is disproportionate to the actual compute and storage needs.

**The core requirement**: a free, permanent TCP address that (a) survives container and host restarts, (b) requires no agent on the connecting side, and (c) has no host dependencies beyond Docker.

## Investigation and Evaluation

The evaluation criteria, ranked by importance:

1. **Address permanence** -- Does the public endpoint survive restarts without manual intervention?
2. **TCP support** -- Can it tunnel raw TCP (MySQL protocol), not just HTTP?
3. **Zero client-side dependencies** -- Does the connecting service (AppSheet) need to install anything?
4. **Zero host dependencies** -- Can the entire setup run inside Docker with no binaries installed on the host?
5. **Cost** -- Is the free tier sufficient for this use case?

playit.gg met all five criteria. Originally built for game server hosting -- a domain where permanent TCP addresses are a hard requirement (players need stable server IPs) -- it provides exactly the tunneling primitive that database exposure needs. The agent runs as a Docker container, the tunnel address is assigned once and persists indefinitely, and the connecting client (AppSheet, or any MySQL client) sees a standard TCP endpoint with no special requirements.

## Solution Architecture

The solution is a single `docker-compose.yml` defining two services on an isolated bridge network:

```
docker-compose.yml
├── mysql (MySQL 8.0) -- no host port exposure
├── playit (playit-agent) -- outbound connection to playit.gg relay
├── network: internal (bridge) -- containers communicate on 3306 internally
└── volumes:
    ├── mysql_data (Docker volume) -- database persistence
    └── ./playit/ (bind mount) -- tunnel identity persistence
```

### Network Isolation

The most consequential design decision is the absence of a `ports:` mapping for the MySQL service:

```yaml
services:
  mysql:
    image: mysql:8.0
    networks:
      - internal
    # Intentionally no "ports:" section
```

Without a port mapping, MySQL is unreachable from the host machine and the public internet. The only path to the database is through the playit-agent container, which shares the `internal` bridge network and can reach MySQL on port 3306 internally.

This provides defense in depth:

- If the host firewall is misconfigured, MySQL is still not exposed.
- If another service on the host binds to port 3306, there is no conflict.
- The tunnel becomes the single, auditable, revocable entry point for all external access.

### Least-Privilege Database Access

The initialization script creates a dedicated user for AppSheet with the minimum necessary privileges:

```sql
CREATE USER IF NOT EXISTS 'appsheet_user'@'%'
  IDENTIFIED WITH mysql_native_password BY '${MYSQL_PASSWORD}';

GRANT SELECT, INSERT, UPDATE, DELETE
  ON `appsheet_db`.*
  TO 'appsheet_user'@'%';
```

This user cannot `CREATE TABLE`, `DROP TABLE`, `ALTER TABLE`, or perform any administrative operations. The blast radius of a credential compromise is bounded to data manipulation within a single database. Schema integrity and server configuration are preserved even in a worst-case scenario.

The choice of `mysql_native_password` over `caching_sha2_password` (MySQL 8.0's default) is a compatibility decision. AppSheet and many MySQL client libraries handle `mysql_native_password` without additional configuration, while `caching_sha2_password` can require SSL or specific client library versions.

### Tunnel Identity Portability

```yaml
volumes:
  - ./playit:/data    # agent identity persists here
```

The playit agent stores its identity (agent key, tunnel mappings, session state) in the `/data` directory inside the container. By bind-mounting this to `./playit/` on the host, the tunnel identity becomes part of the project directory.

This enables a portability guarantee: copying the entire project folder to a new machine and running `docker compose up -d` produces a working stack with the same public tunnel address. No re-registration, no new tunnel creation, no AppSheet reconfiguration.

The `.gitignore` is configured to exclude the playit identity files from version control (they contain the agent secret) while preserving the directory structure via `.gitkeep`:

```gitignore
playit/claim_*.json
playit/*.toml
playit/agent-*
```

### MySQL Configuration

The custom MySQL configuration (`mysql/conf.d/custom.cnf`) is tuned for this specific use case:

```ini
character-set-server  = utf8mb4          # Full Unicode -- required for international data
max_connections       = 50               # Right-sized for AppSheet + development
slow_query_log        = 1                # Visibility into AppSheet-generated queries
long_query_time       = 2                # Flag anything over 2 seconds
```

The slow query log deserves specific mention. When AppSheet generates SQL queries, the developer has no direct control over the query structure. Queries that perform poorly are invisible without the slow query log. Enabling it by default ensures that performance problems surface early, during development, rather than after deployment.

## Operational Workflow

### Initial Setup

The kit provides platform-specific setup scripts (`setup.bat` for Windows, `setup.sh` for Linux/macOS) that handle:

1. Copying `.env.example` to `.env` if it does not exist
2. Prompting the user to edit credentials before proceeding
3. Creating required directories
4. Running `docker compose up -d`

The remaining steps (creating the playit.gg account, generating an agent secret key, creating a TCP tunnel) are manual but documented step-by-step in the README. These steps involve the playit.gg web dashboard and cannot be automated without an API integration.

### Ongoing Operation

After initial setup, the operational model is:

- **Start**: `docker compose up -d`
- **Stop**: `docker compose down` (data persists in Docker volume)
- **Reset database**: `docker compose down -v` (destroys data volume, init script re-runs on next start)
- **View logs**: `docker compose logs mysql` / `docker compose logs playit`
- **Move to new machine**: Copy folder, run `docker compose up -d`

### Credential Management

Credentials are managed via environment variables:

- `.env.example` is checked into version control as a template
- `.env` (actual credentials) is gitignored
- The playit secret key is passed to the agent container via the `SECRET_KEY` environment variable
- MySQL root and user passwords are passed to the MySQL container via standard MySQL Docker image environment variables

## Results

| Metric | Before (ngrok) | After (playit.gg) |
|---|---|---|
| Tunnel address permanence | Changes on every restart | Permanent |
| Manual reconfiguration needed | Every restart | Never (after initial setup) |
| Monthly cost | $0 (free tier) | $0 (free tier) |
| Host dependencies | ngrok binary | Docker only |
| MySQL exposure to host | Port 3306 open | No port exposure |
| AppSheet user privileges | Varies (often root) | SELECT/INSERT/UPDATE/DELETE only |
| Machine migration effort | Full reconfiguration | Copy folder + one command |

## Broader Applicability

The pattern established by this kit generalizes beyond AppSheet and MySQL:

**Database substitution**: Replace `mysql:8.0` with `postgres:16`, `mariadb:11`, or `mongo:7` and adjust the init script. The tunnel layer is database-agnostic.

**SaaS platform substitution**: Any platform that connects to a database via TCP -- Retool, Appsmith, Metabase, NocoDB, Baserow -- can use the same tunnel without modification.

**Non-database services**: The playit.gg tunnel works for any TCP service. A development API server, a message broker, or a custom service can be exposed through the same pattern.

**Team development**: Multiple developers can run independent instances of this kit, each with their own tunnel address, without coordinating port assignments or sharing infrastructure.

## Lessons Learned

1. **Game server infrastructure solves database problems**. playit.gg was not built for database tunneling, but the requirements (permanent TCP, no client agent, free tier) overlap completely. Looking outside the "database tools" category revealed the best solution.

2. **Not exposing ports is a feature, not a limitation**. The initial instinct is to add `ports: - "3306:3306"` for local debugging. Removing it entirely forces all access through the tunnel, which is both more secure and more representative of how the production path works.

3. **Tunnel identity as a portable artifact**. Treating the playit agent state as a project artifact (bind-mounted, copied with the project) rather than machine-local state (stored in a system directory) is what makes zero-reconfiguration migration possible.

4. **Slow query logging matters most when you do not control the queries**. When a SaaS platform generates SQL, the developer needs observability into query performance without access to the query generation logic. Enabling the slow query log by default is cheap insurance.
