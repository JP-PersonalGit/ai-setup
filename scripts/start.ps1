$ErrorActionPreference = "Stop"
Set-Location D:\ai-setup

docker info | Out-Null
docker compose up -d obsidian openclaw-gateway
docker compose ps
