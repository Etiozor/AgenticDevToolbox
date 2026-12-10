<#
.SYNOPSIS
  Installe la config agentique commune sur ce poste Windows. Idempotent, sans droits admin,
  sans Python (rendu MCP natif PowerShell, compatible Windows PowerShell 5.1).
  Normalement appelé par le skill init-nouveau-pc, qui pose les questions avant.
.DESCRIPTION
  Couches, de la plus basse à la plus haute : vault\ (socle) -> profiles\<profil>\ -> overlay.
  Chaque couche peut contenir instructions\AGENTS.md, skills\<nom>\SKILL.md, mcp\servers.json.
.EXAMPLE
  .\scripts\install.ps1 -Vault "C:\Users\moi\SecondCerveau" -Palace "C:\Users\moi\.mempalace\perso"
  .\scripts\install.ps1 -ProfileName client-a -Palace "D:\mempalace\client-a" -Overlay "D:\client-a-agentic"
  .\scripts\install.ps1 -Vault ... -DryRun
#>
param(
  [string]$Vault = "",          # vault Obsidian (dossier contenant .obsidian\)
  [string]$Palace = "",         # palace MemPalace ; vide = MemPalace local désactivé
  [string]$ProfileName = "perso",   # perso ou nom du client ($Profile est réservé par PowerShell)
  [string]$Overlay = "",        # couche privée hors dépôt (ex. clone d'un repo propre au client)
  [string]$MempalaceCmd = "",   # commande du serveur MCP ; vide = auto-détection
  [switch]$DryRun
)
$ErrorActionPreference = "Stop"

$Repo = (Resolve-Path "$PSScriptRoot\..").Path
$UserHome = if ($env:AGENTIC_TEST_HOME) { $env:AGENTIC_TEST_HOME } else { $HOME }   # CI
$AgenticHome = Join-Path $UserHome ".agentic"
$CopilotHome = if ($env:COPILOT_HOME) { $env:COPILOT_HOME } else { Join-Path $UserHome ".copilot" }
$Utf8 = New-Object System.Text.UTF8Encoding($false)   # UTF-8 sans BOM

function Write-Text($Path, $Text) {
  if ($DryRun) { Write-Host "[dry-run] écrit $Path"; return }
  New-Item -ItemType Directory -Force (Split-Path $Path) | Out-Null
  [IO.File]::WriteAllText($Path, $Text, $Utf8)
}
function Read-Text($Path) { if (Test-Path $Path) { [IO.File]::ReadAllText($Path) } else { "" } }
function Backup($Path) { if ((-not $DryRun) -and (Test-Path $Path)) { Copy-Item $Path "$Path.bak" -Force } }
function Is-Link($Path) {
  if (-not (Test-Path -LiteralPath $Path)) {   # jonction cassée : Test-Path répond faux
    try { $i = Get-Item -LiteralPath $Path -Force } catch { return $false }
  } else { $i = Get-Item -LiteralPath $Path -Force }
  return [bool]($i.Attributes -band [IO.FileAttributes]::ReparsePoint)
}
function Link-Target($Path) { try { [string]((Get-Item -LiteralPath $Path -Force).Target) } catch { "" } }
function Remove-Link($Path) {
  if ($DryRun) { Write-Host "[dry-run] supprime le lien $Path"; return }
  cmd /c rmdir "$Path" | Out-Null
}
function New-Junction($Link, $Target) {
  if ($DryRun) { Write-Host "[dry-run] jonction $Link -> $Target"; return }
  $exists = (Test-Path -LiteralPath $Link) -or (Is-Link $Link)
  if ($exists) {
    if (-not (Is-Link $Link)) { Write-Warning "$Link existe déjà (pas un lien), ignoré"; return }
    cmd /c rmdir "$Link" | Out-Null
  }
  cmd /c mklink /J "$Link" "$Target" | Out-Null
}
function Set-ManagedBlock($Path, $Body) {
  $existing = Read-Text $Path
  $existing = [regex]::Replace($existing, '(?s)\r?\n?<!-- agentic:begin -->.*?<!-- agentic:end -->\r?\n?', '')
  $sep = if ($existing.Trim()) { "`n" } else { "" }
  Write-Text $Path ($existing.TrimEnd() + $sep + "<!-- agentic:begin -->`n" + $Body.TrimEnd() + "`n<!-- agentic:end -->`n")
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
if ($Overlay) { $Overlay = (Resolve-Path $Overlay).Path }
$ProfileDir = Join-Path $Repo "profiles\$ProfileName"
if (-not (Test-Path $ProfileDir)) { $ProfileDir = "" }

# --- 1. ~\.agentic : jonctions vers les couches + contexte machine ----------------
if (-not $DryRun) { New-Item -ItemType Directory -Force $AgenticHome | Out-Null }
New-Junction (Join-Path $AgenticHome "instructions") (Join-Path $Repo "vault\instructions")
foreach ($pair in @(@("profile", $ProfileDir), @("overlay", $Overlay))) {
  $lnk = Join-Path $AgenticHome $pair[0]
  if ($pair[1]) { New-Junction $lnk $pair[1] } elseif (Is-Link $lnk) { Remove-Link $lnk }
}

# Couches : chemin réel, et chemin « via » ~\.agentic (les liens créés passent par là)
$Layers = @(@{ Key = "socle"; Real = (Join-Path $Repo "vault"); Via = (Join-Path $Repo "vault") })
if ($ProfileDir) { $Layers += @{ Key = "profile"; Real = $ProfileDir; Via = (Join-Path $AgenticHome "profile") } }
if ($Overlay)    { $Layers += @{ Key = "overlay"; Real = $Overlay;    Via = (Join-Path $AgenticHome "overlay") } }

$InstrFiles  = @((Join-Path $AgenticHome "instructions\AGENTS.md"), (Join-Path $AgenticHome "local.md"))
$CopilotDirs = @(Join-Path $AgenticHome "instructions")
$ClaudeExtra = ""
foreach ($L in $Layers | Where-Object { $_.Key -ne "socle" }) {
  if (Test-Path (Join-Path $L.Real "instructions\AGENTS.md")) {
    $InstrFiles  += Join-Path $L.Via "instructions\AGENTS.md"
    $CopilotDirs += Join-Path $L.Via "instructions"
    $ClaudeExtra += "`n@" + (To-Slash (Join-Path $L.Via "instructions\AGENTS.md"))
  }
}

$clientNote = if ($ProfileName -ne "perso") { " (poste/mandat client : règles de confidentialité client actives)" } else { "" }
$vaultTxt  = if ($Vault)  { "``$Vault``" }  else { "non configuré" }
$palaceTxt = if ($Palace) { "``$Palace``" } else { "non configuré" }
$layersTxt = "socle"
if ($ProfileDir) { $layersTxt += " + profiles/$ProfileName" }
if ($Overlay)    { $layersTxt += " + overlay ``$Overlay``" }
$LocalMd = @"
# Contexte de ce poste
<!-- Généré par AgenticDevToolbox/scripts/install.ps1 — ne pas versionner, ne pas éditer à la main. -->

- Profil actif : ``$ProfileName``$clientNote
- Couches actives : $layersTxt
- Vault Obsidian : $vaultTxt (variable ``OBSIDIAN_VAULT``)
- Palace MemPalace : $palaceTxt (variable ``MEMPALACE_PALACE_PATH``)
- Toolbox : ``$Repo`` (variable ``AGENTIC_TOOLBOX``)
- Installé le : $(Get-Date -Format yyyy-MM-dd) sur ``$env:COMPUTERNAME``
"@
Write-Text (Join-Path $AgenticHome "local.md") $LocalMd

# --- 2. Variables d'environnement utilisateur ----------------------------------
# OPENCODE_DISABLE_CLAUDE_CODE_PROMPT : OpenCode lit sinon aussi ~\.claude\CLAUDE.md, ce qui
# doublonnerait nos instructions (déjà déclarées explicitement dans opencode.jsonc).
$vars = [ordered]@{ AGENTIC_TOOLBOX = $Repo; AGENTIC_PROFILE = $ProfileName;
           OBSIDIAN_VAULT = $Vault; MEMPALACE_PALACE_PATH = $Palace;
           OPENCODE_DISABLE_CLAUDE_CODE_PROMPT = "1";
           COPILOT_CUSTOM_INSTRUCTIONS_DIRS = ($CopilotDirs -join ",") }
foreach ($k in $vars.Keys) {
  if ($DryRun) { Write-Host "[dry-run] env $k=$($vars[$k])"; continue }
  $v = if ($vars[$k]) { $vars[$k] } else { $null }   # vide = supprime la variable
  [Environment]::SetEnvironmentVariable($k, $v, "User")
  try { Set-Item "env:$k" $vars[$k] } catch { }
}

# --- 3. Skills : une jonction par skill dans ~\.claude\skills ------------------
# (lu par Claude Code, OpenCode et Copilot ; on ne touche pas aux skills installés par d'autres outils)
$SkillsDir = Join-Path $UserHome ".claude\skills"
if (-not $DryRun) { New-Item -ItemType Directory -Force $SkillsDir | Out-Null }
Get-ChildItem $SkillsDir -Force -ErrorAction SilentlyContinue | Where-Object { Is-Link $_.FullName } |
  ForEach-Object {   # nettoie nos anciens liens (changement de profil, skill supprimé)
    $t = Link-Target $_.FullName
    if ($t.StartsWith($Repo, "OrdinalIgnoreCase") -or $t.StartsWith($AgenticHome, "OrdinalIgnoreCase") -or
        -not (Test-Path -LiteralPath $_.FullName)) { Remove-Link $_.FullName }
  }
foreach ($L in $Layers) {   # couche haute en dernier : elle gagne en cas de doublon
  $sd = Join-Path $L.Real "skills"
  if (-not (Test-Path $sd)) { continue }
  Get-ChildItem $sd -Directory | Where-Object { Test-Path (Join-Path $_.FullName "SKILL.md") } |
    ForEach-Object { New-Junction (Join-Path $SkillsDir $_.Name) (Join-Path $L.Via "skills\$($_.Name)") }
}

# --- 4. Claude Code : bloc géré dans ~\.claude\CLAUDE.md -------------------------
$block = Read-Text (Join-Path $Repo "vault\instructions\CLAUDE.md")
Set-ManagedBlock (Join-Path $UserHome ".claude\CLAUDE.md") ($block.TrimEnd() + "`n" + $ClaudeExtra)

# --- 5. Copilot : contexte du poste (les instructions communes passent par la variable) --
if (-not $DryRun) { New-Item -ItemType Directory -Force $CopilotHome | Out-Null }
Set-ManagedBlock (Join-Path $CopilotHome "copilot-instructions.md") $LocalMd

# --- 6. MemPalace : commande du serveur MCP -----------------------------------
if (-not $MempalaceCmd) {
  foreach ($c in "mempalace-mcp", "mempalace-code-mcp") {
    if (Get-Command $c -ErrorAction SilentlyContinue) { $MempalaceCmd = $c; break }
  }
  if (-not $MempalaceCmd) { $MempalaceCmd = "python -m mempalace.mcp_server" }
}

# --- 7. Registre MCP : sélection et rendu (même logique que scripts/lib/agentic.py) ----
$Ctx = @{ AGENTIC_HOME = $AgenticHome; AGENTIC_TOOLBOX = $Repo; AGENTIC_PROFILE = $ProfileName;
          OBSIDIAN_VAULT = $Vault; MEMPALACE_PALACE_PATH = $Palace; MEMPALACE_CMD = $MempalaceCmd }
function Ctx-Get($k) {
  if ($Ctx.ContainsKey($k) -and $Ctx[$k]) { return [string]$Ctx[$k] }
  $v = [Environment]::GetEnvironmentVariable($k); if ($v) { return $v } else { return "" }
}
function Subst($s) { [regex]::Replace([string]$s, '\{\{([A-Za-z0-9_]+)\}\}', { param($m) Ctx-Get $m.Groups[1].Value }) }
function Subst-Map($obj) {
  $h = [ordered]@{}
  if ($obj) { foreach ($p in $obj.PSObject.Properties) { $h[$p.Name] = Subst $p.Value } }
  return $h
}
function Has($obj, $name) { return [bool]($obj.PSObject.Properties.Name -contains $name) }
function Skip-Reason($s) {
  if ((Has $s "enabled") -and ($s.enabled -eq $false)) { return "désactivé" }
  $profiles = @(if (Has $s "profiles") { $s.profiles } else { "*" })
  $p = $ProfileName
  if (($profiles -contains "!$p") -or (($profiles -contains "!client") -and $p -ne "perso")) { return "exclu du profil $p" }
  if (-not (($profiles -contains "*") -or ($profiles -contains $p) -or (($profiles -contains "client") -and $p -ne "perso"))) {
    return "réservé aux profils $($profiles -join ', ')"
  }
  if ((Has $s "os") -and -not (@($s.os) -contains "windows")) { return "OS windows hors $(@($s.os) -join ', ')" }
  foreach ($r in @(if (Has $s "requires") { $s.requires })) {
    if ($r -eq "palace" -and -not $Palace) { return "pas de palace sur ce poste" }
    if ($r -eq "vault" -and -not $Vault) { return "pas de vault sur ce poste" }
    if ($r -like "env:*" -and -not (Ctx-Get $r.Substring(4))) { return "variable $($r.Substring(4)) absente" }
    if ($r -like "cmd:*" -and -not (Get-Command $r.Substring(4) -ErrorAction SilentlyContinue)) { return "commande $($r.Substring(4)) introuvable" }
  }
  return $null
}

$Registry = [ordered]@{}
foreach ($L in $Layers) {
  $f = Join-Path $L.Real "mcp\servers.json"
  if (-not (Test-Path $f)) { continue }
  $data = (Read-Text $f) | ConvertFrom-Json
  foreach ($p in $data.servers.PSObject.Properties) {
    $only = @($p.Value.PSObject.Properties.Name)
    if ($Registry.Contains($p.Name) -and $only.Count -eq 1 -and $only[0] -eq "enabled") {
      $Registry[$p.Name] | Add-Member -NotePropertyName enabled -NotePropertyValue $p.Value.enabled -Force
    } else { $Registry[$p.Name] = $p.Value }
  }
}

$Chosen = [ordered]@{}; $Skipped = [ordered]@{}
foreach ($name in $Registry.Keys) {
  $s = $Registry[$name]
  $why = Skip-Reason $s
  if ($why) { $Skipped[$name] = $why; continue }
  $targets = @(if (Has $s "targets") { $s.targets } else { "opencode", "claude", "copilot" })
  if (Has $s "url") {
    $r = @{ Kind = "http"; Url = (Subst $s.url); Headers = (Subst-Map $s.headers); Targets = $targets }
  } else {
    # @(...) autour du if : sinon PowerShell déroule un tableau d'un seul élément en chaîne
    $cmd = @(if ($s.command -is [string]) { (Subst $s.command) -split '\s+' | Where-Object { $_ } }
             else { $s.command | ForEach-Object { Subst $_ } })
    if ($cmd.Count -eq 0) { $Skipped[$name] = "invalide (commande vide)"; continue }
    $r = @{ Kind = "stdio"; Command = $cmd; Env = (Subst-Map $s.env); Targets = $targets }
  }
  $Chosen[$name] = $r
}
function To-OcEnv($h) {
  $o = [ordered]@{}; foreach ($k in $h.Keys) { $o[$k] = [regex]::Replace($h[$k], '\$\{([A-Za-z0-9_]+)\}', '{env:$1}') }; $o
}
function Rest($a) { if ($a.Count -gt 1) { ,@($a[1..($a.Count - 1)]) } else { ,@() } }

$StateFile = Join-Path $AgenticHome "state.json"
$State = if (Test-Path $StateFile) { (Read-Text $StateFile) | ConvertFrom-Json } else { $null }
$Prev = @{ claude = @(); copilot = @() }
if ($State -and (Has $State "mcp")) {
  foreach ($t in "claude", "copilot") { if (Has $State.mcp $t) { $Prev[$t] = @($State.mcp.$t) } }
}
$Managed = [ordered]@{}
foreach ($t in "opencode", "claude", "copilot") {
  $Managed[$t] = @($Chosen.Keys | Where-Object { $Chosen[$_].Targets -contains $t })
}

# OpenCode : config entière rendue depuis le modèle
# (noms de variables insensibles à la casse en PowerShell : $ocMcp ≠ $Oc, le chemin)
$ocMcp = [ordered]@{}
foreach ($n in $Managed.opencode) {
  $r = $Chosen[$n]
  if ($r.Kind -eq "http") {
    $d = [ordered]@{ type = "remote"; url = $r.Url; enabled = $true }
    if ($r.Headers.Count) { $d.headers = To-OcEnv $r.Headers }
  } else {
    $d = [ordered]@{ type = "local"; command = $r.Command; enabled = $true }
    if ($r.Env.Count) { $d.environment = To-OcEnv $r.Env }
  }
  $ocMcp[$n] = $d
}
$OcDir = Join-Path $UserHome ".config\opencode"
$Oc = Join-Path $OcDir "opencode.jsonc"
$instrJson = ConvertTo-Json -InputObject @($InstrFiles | ForEach-Object { To-Slash $_ }) -Compress
$mcpJson = if ($ocMcp.Count) { ConvertTo-Json -InputObject $ocMcp -Depth 10 } else { "{}" }
$tpl = Read-Text (Join-Path $Repo "vault\settings\opencode.template.jsonc")
$tpl = $tpl.Replace("__INSTRUCTIONS__", $instrJson).Replace("__MCP__", $mcpJson)
Backup $Oc
Write-Text $Oc $tpl

# Copilot (CLI + harnais Copilot de VS Code) : fusion dans mcp-config.json
$CpFile = Join-Path $CopilotHome "mcp-config.json"
$cp = [ordered]@{}
$cpRoot = [ordered]@{}
if (Test-Path $CpFile) {
  try {
    $cur = (Read-Text $CpFile) | ConvertFrom-Json
    foreach ($p in $cur.PSObject.Properties) { $cpRoot[$p.Name] = $p.Value }
    if (Has $cur "mcpServers") { foreach ($p in $cur.mcpServers.PSObject.Properties) { $cp[$p.Name] = $p.Value } }
  } catch { Write-Warning "$CpFile illisible, il sera remplacé (copie en .bak)" }
}
foreach ($n in $Prev.copilot) { if ($cp.Contains($n)) { $cp.Remove($n) } }
foreach ($n in $Managed.copilot) {
  $r = $Chosen[$n]
  if ($r.Kind -eq "http") {
    $d = [ordered]@{ type = "http"; url = $r.Url; tools = @("*") }
    if ($r.Headers.Count) { $d.headers = $r.Headers }
  } else {
    $d = [ordered]@{ type = "local"; command = $r.Command[0]; args = (Rest $r.Command); tools = @("*") }
    if ($r.Env.Count) { $d.env = $r.Env }
  }
  $cp[$n] = $d
}
$cpRoot["mcpServers"] = $cp
Backup $CpFile
Write-Text $CpFile ((ConvertTo-Json -InputObject $cpRoot -Depth 10) + "`n")

# Claude Code : portée user, via la CLI. « mcp add » plutôt que « add-json » : pas de JSON
# à faire passer en argument (Windows PowerShell 5.1 casse les guillemets des exe natifs).
$claude = Get-Command claude -ErrorAction SilentlyContinue
if ($claude) {
  $toRemove = @($Prev.claude) + @($Managed.claude) | Select-Object -Unique
  foreach ($n in $toRemove) {
    if ($DryRun) { Write-Host "[dry-run] claude mcp remove --scope user $n"; continue }
    try { & claude mcp remove --scope user $n 2>$null | Out-Null } catch { }
  }
  foreach ($n in $Managed.claude) {
    $r = $Chosen[$n]
    if ($r.Kind -eq "http") {
      $a = @("mcp", "add", "--scope", "user", "--transport", "http")
      foreach ($k in $r.Headers.Keys) { $a += @("--header", "${k}: $($r.Headers[$k])") }
      $a += @($n, $r.Url)
    } else {
      $a = @("mcp", "add", "--scope", "user")
      foreach ($k in $r.Env.Keys) { $a += @("-e", "$k=$($r.Env[$k])") }
      $a += @($n, "--") + $r.Command
    }
    if ($DryRun) { Write-Host "[dry-run] claude $($a -join ' ')"; continue }
    & claude @a | Out-Null
    if ($LASTEXITCODE) { Write-Warning "claude mcp add $n a échoué (code $LASTEXITCODE)" }
  }
} else { $Managed.claude = $Prev.claude }   # rien touché : on garde l'ancien état

if (-not $DryRun) {
  $st = [ordered]@{}
  if ($State) { foreach ($p in $State.PSObject.Properties) { $st[$p.Name] = $p.Value } }
  $st["mcp"] = $Managed
  Write-Text $StateFile ((ConvertTo-Json -InputObject $st -Depth 10) + "`n")
}

Write-Host "MCP actifs : $(if ($Chosen.Count) { ($Chosen.Keys | Sort-Object) -join ', ' } else { 'aucun' })"
foreach ($n in $Skipped.Keys) { Write-Host "   ignoré  ${n} : $($Skipped[$n])" }
Write-Host "✅ Installé (profil $ProfileName, couches : $layersTxt). Ouvre un nouveau terminal."
Write-Host "   Vault : $(if ($Vault) { $Vault } else { '—' }) | Palace : $(if ($Palace) { $Palace } else { '—' })"
Write-Host "   Vérifier : .\scripts\doctor.ps1"
