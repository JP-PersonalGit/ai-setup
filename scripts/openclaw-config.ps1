$ErrorActionPreference = "Stop"
Set-Location D:\ai-setup

$batch = '[{"path":"gateway.mode","value":"local"},{"path":"gateway.bind","value":"lan"},{"path":"gateway.controlUi.allowedOrigins","value":["http://localhost:18789","http://127.0.0.1:18789"]},{"path":"models.providers.ollama.models","value":[{"id":"gemma4-claude","name":"gemma4-claude","reasoning":false,"input":["text"],"contextWindow":32768,"contextTokens":32768,"maxTokens":8192,"compat":{"supportsUsageInStreaming":true,"supportsTools":true,"supportsJsonSchemaResponseFormat":true},"api":"ollama"}]}]'
$batch | Set-Content -Encoding ascii "$PSScriptRoot\..\model.json"

docker compose cp "$PSScriptRoot\..\model.json" openclaw-gateway:/tmp/model.json
docker compose exec openclaw-gateway node dist/index.js config set --batch-file /tmp/model.json --replace
docker compose exec openclaw-gateway node dist/index.js models set ollama/gemma4-claude
docker compose restart openclaw-gateway
docker compose exec openclaw-gateway node dist/index.js models status
