$date = Get-Date -Format yyyyMMdd
$dest = "D:\Sauvegardes\$date"

robocopy "D:\ai-setup\vault" "$dest\vault" /E /R:1 /W:1 | Out-Null
robocopy "D:\ai-setup\claude-config" "$dest\claude-config" /E /R:1 /W:1 | Out-Null
robocopy "D:\projets\openclaw-projects" "$dest\openclaw-projects" /E /R:1 /W:1 | Out-Null

Write-Host "Sauvegarde créée : $dest"
