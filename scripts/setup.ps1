$ErrorActionPreference = "Stop"
$root = "D:\ai-setup"

$dirs = @("$root\vault", "$root\claude-config", "$root\claude", "D:\ollama\models", "D:\projets\openclaw-projects")
$dirs | ForEach-Object { New-Item -ItemType Directory -Force -Path $_ | Out-Null }

if (-not (Test-Path "$root\.env")) {
    $secure = Read-Host "Mot de passe Obsidian" -AsSecureString
    $plain  = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure))
    $token  = [guid]::NewGuid().ToString("N") + [guid]::NewGuid().ToString("N")
    @("OBSIDIAN_PASSWORD=$plain", "OPENCLAW_GATEWAY_TOKEN=$token") | Set-Content -Encoding ascii "$root\.env"
}

setx OLLAMA_MODELS "D:\ollama\models"
setx OLLAMA_HOST "0.0.0.0:11434"
setx OLLAMA_KEEP_ALIVE "5m"
setx OLLAMA_FLASH_ATTENTION "1"
setx OLLAMA_KV_CACHE_TYPE "q8_0"

ollama pull gemma4:12b
ollama create gemma4-claude -f "$root\ollama\Modelfile.claude"

Write-Host "Redémarre Windows (ou Ollama) pour appliquer les variables, puis lance start.ps1."
