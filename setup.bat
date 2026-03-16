@echo off
setlocal

echo === MySQL + playit.gg setup (Windows) ===

REM 1. Copy .env.example to .env if .env doesn't exist
if not exist ".env" (
    copy ".env.example" ".env" >nul
    echo Created .env from .env.example
    echo.
    echo  *** EDIT .env NOW before continuing ***
    echo  Set MYSQL_ROOT_PASSWORD, MYSQL_PASSWORD, and PLAYIT_SECRET_KEY
    echo.
    pause
) else (
    echo .env already exists — skipping copy
)

REM 2. Create dirs (docker-compose mounts need them to exist on Windows)
if not exist "playit" mkdir playit
if not exist "mysql\conf.d" mkdir mysql\conf.d
if not exist "mysql\init"   mkdir mysql\init

REM 3. Start the stack
echo Starting containers...
docker compose up -d

if %errorlevel% neq 0 (
    echo.
    echo ERROR: docker compose failed. Is Docker Desktop running?
    pause
    exit /b 1
)

echo.
echo === Stack is up ===
docker compose ps
echo.
echo Next steps:
echo   1. Go to https://playit.gg/account/agents
echo   2. Add Agent ^> copy the secret key ^> paste into .env as PLAYIT_SECRET_KEY
echo   3. docker compose restart playit
echo   4. Back in playit.gg: Tunnels ^> Add Tunnel ^> TCP ^> internal address: mysql:3306
echo   5. Note the public address (e.g. tunnel-xxxx.playit.gg:12345)
echo   6. Configure AppSheet: host=tunnel-xxxx.playit.gg  port=12345  db/user/pass from .env
echo.
pause
