# Twitter/X Thread -- MySQL + playit.gg Tunnel Kit

> Copy each numbered tweet as a separate post in a thread. Keep images/screenshots optional but recommended for tweet 1 and 4.

---

## Tweet 1 (Hook)

I was re-entering my AppSheet database config every time I restarted Docker.

ngrok free tier changes ports on restart. Cloudflare Tunnel needs an agent on both ends (impossible with Google's servers).

So I built a portable MySQL tunnel kit that costs $0/month and never breaks. Thread:

---

## Tweet 2 (Solution)

The fix: MySQL 8.0 + playit.gg in a single docker-compose.yml.

playit.gg gives you a permanent TCP address -- it was built for game servers, but it's exactly what database tunneling needs.

One command: docker compose up -d
One address: never changes across restarts, reboots, or machine migrations.

---

## Tweet 3 (Security design)

The security decisions I'm most proud of:

- MySQL has NO ports exposed to the host. Zero. Only reachable via the internal Docker bridge network through the playit tunnel.

- AppSheet gets a least-privilege user: SELECT, INSERT, UPDATE, DELETE only. No DROP. No CREATE. No admin.

- Credentials in .env (gitignored). Tunnel identity in playit/ (travels with the folder).

---

## Tweet 4 (Portability)

Moving to a new machine:

1. Copy the folder
2. docker compose up -d

That's it. The playit/ directory holds the tunnel identity. Same public address, same connection string, zero reconfiguration.

Works on Windows, Linux, macOS -- same command everywhere.

---

## Tweet 5 (CTA)

This pattern is not AppSheet-specific.

Swap mysql:8.0 for postgres:16 and it works with Retool, Appsmith, Metabase -- any SaaS that needs a direct TCP connection to a self-hosted DB.

Full setup, architecture diagram, and security breakdown on GitHub: [link]

#MySQL #Docker #AppSheet #DevOps #SelfHosted
