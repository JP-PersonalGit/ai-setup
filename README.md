# ai-setup : agents IA locaux sur Windows

Environnement d'agents IA 100 % local : un modèle Ollama sur GPU, Docker pour l'isolation, et deux agents (Claude Code et OpenClaw) qui ne voient que les dossiers autorisés.

> Ce dépôt décrit un état réel, avec ses limites. Il ne prétend pas que tout est opérationnel.

## 1. Architecture

- **Ollama** (natif Windows) : sert le modèle `gemma4-claude` sur le GPU (RTX 5070, 12 Go).
- **Docker Desktop** (WSL 2, données sur `D:`) : héberge Obsidian, OpenClaw et Claude Code.
- **Claude Code** : lancé à la demande, dans un conteneur temporaire, sur un seul projet à la fois.
- **OpenClaw** : service permanent (`openclaw-gateway`), accessible par une interface en terminal.
- **Isolation** : chaque conteneur ne monte que ce dont il a besoin. Les clés et les secrets restent hors du dépôt.

## 2. Arborescence du dépôt

```text
ai-setup/
├── README.md
├── docker-compose.yml
├── .env.example
├── .gitignore
├── claude/
│   └── Dockerfile
├── claude-config/
│   └── settings.json
├── ollama/
│   └── Modelfile.claude
└── scripts/
    ├── setup.ps1
    ├── start.ps1
    ├── stop.ps1
    ├── check.ps1
    ├── backup.ps1
    └── openclaw-config.ps1
```

## 3. `.gitignore`

```gitignore
.env
model.json
vault/
claude-config/
openclaw/
*.tgz
__pycache__/
.venv/
```

`claude-config/settings.json` peut être versionné en version de référence, mais le reste du dossier (historique, mémoire) ne l'est pas. Le dépôt OpenClaw est cloné séparément : ne le versionne pas.

## 4. Fichiers de configuration

### `.env.example`

```env
OBSIDIAN_PASSWORD=
OPENCLAW_GATEWAY_TOKEN=
```

### `claude-config/settings.json`

```json
{
  "permissions": {
    "allow": [
      "Read", "Glob", "Grep", "Edit", "Write",
      "Bash(ls:*)", "Bash(cat:*)", "Bash(find:*)",
      "Bash(git status:*)", "Bash(git diff:*)", "Bash(git log:*)",
      "Bash(python3:*)", "Bash(pwd)"
    ],
    "deny": [
      "Agent", "Task", "WebSearch", "WebFetch",
      "Bash(curl:*)", "Bash(wget:*)", "Bash(rm:*)", "Bash(sudo:*)",
      "Bash(git push:*)", "Read(/etc/**)"
    ]
  }
}
```

### `ollama/Modelfile.claude`

```text
FROM gemma4:12b
PARAMETER num_ctx 32768
PARAMETER temperature 0.3
```

## 5. Scripts PowerShell

### `scripts/setup.ps1`

À lancer une seule fois, pour préparer l'environnement.

```powershell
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
```

### `scripts/start.ps1`

```powershell
$ErrorActionPreference = "Stop"
Set-Location D:\ai-setup

docker info | Out-Null
docker compose up -d obsidian openclaw-gateway
docker compose ps
```

### `scripts/stop.ps1`

```powershell
Set-Location D:\ai-setup
docker compose stop
taskkill /IM "ollama app.exe" /F 2>$null
taskkill /IM ollama.exe /F 2>$null
taskkill /IM llama-server.exe /F 2>$null
```

### `scripts/check.ps1`

Vérifie que chaque brique répond.

```powershell
Set-Location D:\ai-setup

Write-Host "--- Conteneurs"
docker compose ps

Write-Host "--- Ollama"
ollama ps

Write-Host "--- VRAM"
nvidia-smi --query-gpu=memory.used,memory.total --format=csv

Write-Host "--- Liaison OpenClaw -> Ollama"
docker compose exec openclaw-gateway node -e "fetch('http://host.docker.internal:11434/api/tags').then(r=>console.log('OK',r.status)).catch(e=>console.log('KO',e.message))"

Write-Host "--- Isolation Claude Code (ssh absent, seul /workspace visible)"
docker compose --profile manual run --rm --entrypoint sh claude-code -c "ls /home/node/.ssh 2>&1; ls /workspace"
```

### `scripts/backup.ps1`

Sauvegarde hors du setup. Le `.env` n'est jamais copié.

```powershell
$date = Get-Date -Format yyyyMMdd
$dest = "D:\Sauvegardes\$date"

robocopy "D:\ai-setup\vault" "$dest\vault" /E /R:1 /W:1 | Out-Null
robocopy "D:\ai-setup\claude-config" "$dest\claude-config" /E /R:1 /W:1 | Out-Null
robocopy "D:\projets\openclaw-projects" "$dest\openclaw-projects" /E /R:1 /W:1 | Out-Null

Write-Host "Sauvegarde créée : $dest"
```

### `scripts/openclaw-config.ps1`

À lancer après l'onboarding, une fois le Gateway démarré. Les valeurs sont à valider sur ton installation.

```powershell
$ErrorActionPreference = "Stop"
Set-Location D:\ai-setup

$batch = '[{"path":"gateway.mode","value":"local"},{"path":"gateway.bind","value":"lan"},{"path":"gateway.controlUi.allowedOrigins","value":["http://localhost:18789","http://127.0.0.1:18789"]},{"path":"models.providers.ollama.models","value":[{"id":"gemma4-claude","name":"gemma4-claude","reasoning":false,"input":["text"],"contextWindow":32768,"contextTokens":32768,"maxTokens":8192,"compat":{"supportsUsageInStreaming":true,"supportsTools":true,"supportsJsonSchemaResponseFormat":true},"api":"ollama"}]}]'
$batch | Set-Content -Encoding ascii "$PSScriptRoot\..\model.json"

docker compose cp "$PSScriptRoot\..\model.json" openclaw-gateway:/tmp/model.json
docker compose exec openclaw-gateway node dist/index.js config set --batch-file /tmp/model.json --replace
docker compose exec openclaw-gateway node dist/index.js models set ollama/gemma4-claude
docker compose restart openclaw-gateway
docker compose exec openclaw-gateway node dist/index.js models status
```

## 6. Démarche pas à pas

1. Installer Docker Desktop (WSL 2, disque sur `D:\docker`), Ollama et Git.
2. Cloner le dépôt OpenClaw dans `ai-setup\openclaw\`.
3. Lancer `scripts\setup.ps1`, puis redémarrer Windows.
4. Construire les images :
   ```powershell
   docker compose build openclaw-gateway
   docker compose --profile manual build claude-code
   ```
5. Démarrer les services : `scripts\start.ps1`.
6. Faire l'onboarding OpenClaw (fournisseur Ollama, URL `http://host.docker.internal:11434`, sans clé cloud).
7. Lancer `scripts\openclaw-config.ps1`.
8. Vérifier avec `scripts\check.ps1`.
9. Utiliser Claude Code sur un projet : `docker compose --profile manual run --rm claude-code`, avec le projet monté, ou la fonction `claude-dev` du profil PowerShell.

## 7. État de validation

| Élément | Statut | Commentaire |
|---|---|---|
| Ollama + `gemma4-claude` en GPU | Validé | 100 % GPU, contexte 32 768 |
| Connexion Docker vers Ollama | Validé | Testée depuis OpenClaw et Claude Code |
| Claude Code : lecture, écriture, PDF, isolation | Validé | PDF extrait par OCR (tesseract) |
| Obsidian (navigateur) | Validé | Les changements faits sous Windows exigent un rechargement |
| OpenClaw : TUI, modèle, lecture/écriture | En cours | Compaction et actions non exécutées : comportement instable |
| Streamlit depuis Windows | Non validé | Publication de port et écoute sur `0.0.0.0` nécessaires |

Une publication qui annoncerait OpenClaw « opérationnel » serait inexacte.

## 8. Points de sécurité avant publication

- Vérifier qu'aucun fichier ne contient de mot de passe, token ou clé : `.env`, `model.json` et les transcriptions sont exclus.
- Remplacer le nom d'utilisateur Windows dans les chemins et captures d'écran.
- Ne pas inclure le projet de trading ni ses fichiers.
