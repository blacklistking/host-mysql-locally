#!/usr/bin/env bash
set -euo pipefail

echo "=== MySQL + playit.gg setup (Linux/macOS) ==="

# 1. Copy .env.example → .env if missing
if [ ! -f ".env" ]; then
    cp ".env.example" ".env"
    echo "Created .env from .env.example"
    echo ""
    echo "  *** EDIT .env NOW before continuing ***"
    echo "  Set MYSQL_ROOT_PASSWORD, MYSQL_PASSWORD, and PLAYIT_SECRET_KEY"
    echo ""
    read -rp "Press Enter after editing .env to continue..."
else
    echo ".env already exists — skipping copy"
fi

# 2. Create dirs
mkdir -p playit mysql/conf.d mysql/init

# 3. Start the stack
echo "Starting containers..."
docker compose up -d

echo ""
echo "=== Stack is up ==="
docker compose ps
echo ""
echo "Next steps:"
echo "  1. Go to https://playit.gg/account/agents"
echo "  2. Add Agent > copy the secret key > paste into .env as PLAYIT_SECRET_KEY"
echo "  3. docker compose restart playit"
echo "  4. Back in playit.gg: Tunnels > Add Tunnel > TCP > internal address: mysql:3306"
echo "  5. Note the public address (e.g. tunnel-xxxx.playit.gg:12345)"
echo "  6. Configure AppSheet: host=tunnel-xxxx.playit.gg  port=12345  db/user/pass from .env"
