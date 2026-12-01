<#
.SYNOPSIS
  Installe la config agentique commune sur ce poste Windows. Idempotent, sans droits admin.
  Normalement appelé par le skill init-nouveau-pc, qui pose les questions avant.
.EXAMPLE
  .\scripts\install.ps1 -Vault "C:\Users\moi\SecondCerveau" -Palace "C:\Users\moi\.mempalace\perso"
  .\scripts\install.ps1 -ProfileName client-a -Palace "D:\mempalace\client-a"
  .\scripts\install.ps1 -Vault ... -DryRun
#>
param(
  [string]$Vault = "",          # vault Obsidian (dossier contenant .obsidian\)
  [string]$Palace = "",         # palace MemPalace ; vide = MemPalace désactivé
  [string]$ProfileName = "perso",   # perso ou nom du client ($Profile est réservé par PowerShell)
  [string]$MempalaceCmd = "",   # commande du serveur MCP ; vide = auto-détection
  [switch]$DryRun
)
$ErrorActionPreference = "Stop"

$Repo = (Resolve-Path "$PSScriptRoot\..").Path
$AgenticHome = Join-Path $HOME ".agentic"
$Utf8 = New-Object System.Text.UTF8Encoding($false)   # UTF-8 sans BOM

function Write-Text($Path, $Text) {
  if ($DryRun) { Write-Host "[dry-run] écrit $Path"; return }
  [IO.File]::WriteAllText($Path, $Text, $Utf8)
}
function New-Junction($Link, $Target) {
  if ($DryRun) { Write-Host "[dry-run] jonction $Link -> $Target"; return }
  if (Test-Path $Link) {
    $item = Get-Item $Link -Force
    if (-not ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
      Write-Warning "$Link existe déjà (pas un lien), ignoré"; return
    }
    cmd /c rmdir "$Link" | Out-Null
  }
  cmd /c mklink /J "$Link" "$Target" | Out-Null
}
function To-Slash($p) { $p -replace '\\', '/' }

# --- Validation ------------------------------------------------------------
if ($Vault) {
  $Vault = (Resolve-Path $Vault).Path
  if (-not (Test-Path (Join-Path $Vault ".obsidian"))) {
    Write-Warning "$Vault ne contient pas .obsidian\ : est-ce bien un vault ?"
  }
}
if ($Palace) {
  if (-not $DryRun) { New-Item -ItemType Directory -Force $Palace | Out-Null }
  if (Test-Path $Palace) { $Palace = (Resolve-Path $Palace).Path }
}

# --- 1. ~\.agentic : instructions (jonction vers le dépôt) + contexte machine ---
if (-not $DryRun) { New-Item -ItemType Directory -Force $AgenticHome | Out-Null }
New-Junction (Join-Path $AgenticHome "instructions") (Join-Path $Repo "vault\instructions")

$clientNote = if ($ProfileName -ne "perso") { " (poste/mandat client : règles de confidentialité client actives)" } else { "" }
$vaultTxt  = if ($Vault)  { "``$Vault``" }  else { "non configuré" }
$palaceTxt = if ($Palace) { "``$Palace``" } else { "non configuré" }
Write-Text (Join-Path $AgenticHome "local.md") @"
# Contexte de ce poste
<!-- Généré par AgenticDevToolbox/scripts/install.ps1 — ne pas versionner, ne pas éditer à la main. -->

- Profil actif : ``$ProfileName``$clientNote
- Vault Obsidian : $vaultTxt (variable ``OBSIDIAN_VAULT``)
- Palace MemPalace : $palaceTxt (variable ``MEMPALACE_PALACE_PATH``)
- Toolbox : ``$Repo`` (variable ``AGENTIC_TOOLBOX``)
- Installé le : $(Get-Date -Format yyyy-MM-dd) sur ``$env:COMPUTERNAME``
"@

# --- 2. Variables d'environnement utilisateur ----------------------------------
$vars = @{ AGENTIC_TOOLBOX = $Repo; AGENTIC_PROFILE = $ProfileName;
           OBSIDIAN_VAULT = $Vault; MEMPALACE_PALACE_PATH = $Palace }
foreach ($k in $vars.Keys) {
  if ($DryRun) { Write-Host "[dry-run] env $k=$($vars[$k])"; continue }
  $v = if ($vars[$k]) { $vars[$k] } else { $null }   # vide = supprime la variable
  [Environment]::SetEnvironmentVariable($k, $v, "User")
  try { Set-Item "env:$k" $vars[$k] } catch { }
}

# --- 3. Skills : une jonction par skill dans ~\.claude\skills ------------------
# (lu par Claude Code, OpenCode et Copilot ; on ne touche pas aux skills installés par GSD)
$SkillsDir = Join-Path $HOME ".claude\skills"
if (-not $DryRun) { New-Item -ItemType Directory -Force $SkillsDir | Out-Null }
Get-ChildItem (Join-Path $Repo "vault\skills") -Directory |
  Where-Object { Test-Path (Join-Path $_.FullName "SKILL.md") } |
  ForEach-Object { New-Junction (Join-Path $SkillsDir $_.Name) $_.FullName }

# --- 4. Claude Code : bloc géré dans ~\.claude\CLAUDE.md -------------------------
$ClaudeMd = Join-Path $HOME ".claude\CLAUDE.md"
$existing = if (Test-Path $ClaudeMd) { [IO.File]::ReadAllText($ClaudeMd) } else { "" }
$existing = [regex]::Replace($existing, '(?s)\r?\n?<!-- agentic:begin -->.*?<!-- agentic:end -->\r?\n?', '')
$block = [IO.File]::ReadAllText((Join-Path $Repo "vault\instructions\CLAUDE.md"))
$sep = if ($existing.Trim()) { "`n" } else { "" }
Write-Text $ClaudeMd ($existing.TrimEnd() + $sep + "<!-- agentic:begin -->`n" + $block.TrimEnd() + "`n<!-- agentic:end -->`n")

# --- 5. MemPalace : commande du serveur MCP -----------------------------------
if (-not $MempalaceCmd) {
  foreach ($c in "mempalace-mcp", "mempalace-code-mcp") {
    if (Get-Command $c -ErrorAction SilentlyContinue) { $MempalaceCmd = $c; break }
  }
  if (-not $MempalaceCmd) { $MempalaceCmd = "python -m mempalace.mcp_server" }
}
$mpParts = $MempalaceCmd -split '\s+'
$mpJson = "[" + (($mpParts | ForEach-Object { '"' + $_ + '"' }) -join ", ") + "]"
$mpOn = if ($Palace) { "true" } else { "false" }

# --- 6. OpenCode : config globale rendue depuis le modèle ------------------------
$OcDir = Join-Path $HOME ".config\opencode"
$Oc = Join-Path $OcDir "opencode.jsonc"
if (-not $DryRun) {
  New-Item -ItemType Directory -Force $OcDir | Out-Null
  if (Test-Path $Oc) { Copy-Item $Oc "$Oc.bak" -Force }
}
$tpl = [IO.File]::ReadAllText((Join-Path $Repo "vault\settings\opencode.template.jsonc"))
$tpl = $tpl.Replace("__AGENTIC_HOME__", (To-Slash $AgenticHome))
$tpl = $tpl.Replace("__MEMPALACE_CMD__", $mpJson).Replace("__MEMPALACE_ENABLED__", $mpOn)
Write-Text $Oc $tpl

# --- 7. Claude Code : serveur MCP MemPalace (portée user) ------------------------
if ($Palace -and (Get-Command claude -ErrorAction SilentlyContinue)) {
  if ($DryRun) { Write-Host "[dry-run] claude mcp add --scope user mempalace -- $MempalaceCmd" }
  else {
    try { & claude mcp remove --scope user mempalace 2>$null | Out-Null } catch { }
    & claude mcp add --scope user mempalace -e "MEMPALACE_PALACE_PATH=$Palace" -- @mpParts
  }
} elseif ((-not $Palace) -and (Get-Command claude -ErrorAction SilentlyContinue) -and (-not $DryRun)) {
  try { & claude mcp remove --scope user mempalace 2>$null | Out-Null } catch { }
}

Write-Host "✅ Installé (profil $ProfileName). Ouvre un nouveau terminal pour charger les variables."
Write-Host "   Vault : $(if ($Vault) { $Vault } else { '—' }) | Palace : $(if ($Palace) { $Palace } else { '—' }) | MCP : $MempalaceCmd ($mpOn)"
