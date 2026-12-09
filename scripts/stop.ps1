Set-Location D:\ai-setup
docker compose stop
taskkill /IM "ollama app.exe" /F 2>$null
taskkill /IM ollama.exe /F 2>$null
taskkill /IM llama-server.exe /F 2>$null
