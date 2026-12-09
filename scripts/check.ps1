Set-Location D:\ai-setup

Write-Host "--- Conteneurs"
docker compose ps

Write-Host "--- Ollama"
ollama ps

Write-Host "--- VRAM"
nvidia-smi --query-gpu=memory.used,memory.total --format=csv

Write-Host "--- Liaison OpenClaw vers Ollama"
docker compose exec openclaw-gateway node -e "fetch('http://host.docker.internal:11434/api/tags').then(r=>console.log('OK',r.status)).catch(e=>console.log('KO',e.message))"

Write-Host "--- Isolation Claude Code (ssh absent, seul /workspace visible)"
docker compose --profile manual run --rm --entrypoint sh claude-code -c "ls /home/node/.ssh 2>&1; ls /workspace"
