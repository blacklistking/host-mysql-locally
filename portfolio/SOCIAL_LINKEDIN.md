# LinkedIn Post -- MySQL + playit.gg Tunnel Kit

> Copy everything below the line into LinkedIn. The post is formatted for LinkedIn's text editor.

---

I kept breaking my AppSheet database connection every time I restarted Docker.

The culprit: ngrok's free tier assigns a new port on every restart. So every reboot meant logging into AppSheet, updating the host, updating the port, testing the connection, fixing it again when it still didn't work.

Cloudflare Tunnel? Requires an agent on both ends. You cannot install cloudflared on Google's servers. Dead end.

So I built a portable kit that solves this permanently:

MySQL 8.0 + playit.gg, packaged in a single docker-compose.yml.

Here is what makes it different:

-- One command to start: docker compose up -d
-- Permanent TCP address that never changes across restarts
-- MySQL is NOT exposed to the host network (zero attack surface)
-- AppSheet user gets SELECT/INSERT/UPDATE/DELETE only (no DROP, no CREATE)
-- Copy the folder to a new machine, run one command, same address works
-- Total cost: $0/month

The key insight was that playit.gg -- originally built for game server hosting -- provides exactly what database tunneling needs: free, permanent TCP addresses with no host-side dependencies beyond a Docker container.

Security decisions that mattered:

The docker-compose.yml intentionally has no "ports:" section for MySQL. The database is invisible to the host and the internet. The only way to reach it is through the playit tunnel inside the Docker bridge network. If someone compromises the tunnel credentials, the least-privilege DB user limits damage to data reads and writes in a single database -- no schema changes, no admin access.

This pattern works beyond AppSheet. Swap MySQL for Postgres and it works with Retool, Appsmith, or Metabase. Any SaaS that needs a direct TCP connection to a self-hosted database.

Link to the full setup and architecture breakdown in comments.

#SelfHosted #MySQL #Docker #AppSheet #NoCode #DevOps #Networking #OpenSource #playit
