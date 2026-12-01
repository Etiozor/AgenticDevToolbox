<#
.SYNOPSIS
  Diagnostic d'un poste Windows installé. Ne modifie rien.
.EXAMPLE
  .\scripts\doctor.ps1
  .\scripts\doctor.ps1 -NoFetch
#>
param([switch]$NoFetch)
$Repo = (Resolve-Path "$PSScriptRoot\..").Path
$UserHome = if ($env:AGENTIC_TEST_HOME) { $env:AGENTIC_TEST_HOME } else { $HOME }
$AgenticHome = Join-Path $UserHome ".agentic"
$CopilotHome = if ($env:COPILOT_HOME) { $env:COPILOT_HOME } else { Join-Path $UserHome ".copilot" }
$script:Ok = 0; $script:Warn = 0; $script:Err = 0
function Ok($m)   { Write-Host "✅ $m"; $script:Ok++ }
function Warn($m) { Write-Host "⚠️  $m"; $script:Warn++ }
function Err($m)  { Write-Host "❌ $m"; $script:Err++ }
function Strip-Jsonc($t) {   # retire // et /* */ hors chaînes
  $sb = New-Object System.Text.StringBuilder; $i = 0; $n = $t.Length; $inStr = $false
  while ($i -lt $n) {
    $c = $t[$i]
    if ($inStr) {
      [void]$sb.Append($c)
      if ($c -eq '\' -and $i + 1 -lt $n) { [void]$sb.Append($t[$i + 1]); $i += 2; continue }
      if ($c -eq '"') { $inStr = $false }; $i++
    } elseif ($c -eq '"') { $inStr = $true; [void]$sb.Append($c); $i++ }
    elseif ($i + 1 -lt $n -and $c -eq '/' -and $t[$i + 1] -eq '/') { while ($i -lt $n -and $t[$i] -ne "`n") { $i++ } }
    elseif ($i + 1 -lt $n -and $c -eq '/' -and $t[$i + 1] -eq '*') { $e = $t.IndexOf("*/", $i + 2); $i = if ($e -lt 0) { $n } else { $e + 2 } }
    else { [void]$sb.Append($c); $i++ }
  }
  $sb.ToString()
}
function Json-Ok($path, [switch]$Jsonc) {
  try { $t = [IO.File]::ReadAllText($path); if ($Jsonc) { $t = Strip-Jsonc $t }; $null = $t | ConvertFrom-Json; $true } catch { $false }
}
function UserEnv($k) { [Environment]::GetEnvironmentVariable($k, "User") }

Write-Host "== Contexte"
$local = Join-Path $AgenticHome "local.md"
if (Test-Path $local) { Ok "local.md présent ($((Select-String -Path $local -Pattern 'Profil actif' | Select-Object -First 1).Line.TrimStart('- ')))" }
else { Err "$local absent : poste non initialisé (skill init-nouveau-pc)" }
$stale = @("AGENTIC_PROFILE", "OBSIDIAN_VAULT", "COPILOT_CUSTOM_INSTRUCTIONS_DIRS") |
  Where-Object { [string](UserEnv $_) -ne [string][Environment]::GetEnvironmentVariable($_) }
if ($stale) { Warn "variables pas à jour dans ce terminal ($($stale -join ', ')) : ouvre un nouveau terminal" }
else { Ok "variables chargées dans ce terminal" }
if ((UserEnv "OPENCODE_DISABLE_CLAUDE_CODE_PROMPT") -ne "1") { Warn "OPENCODE_DISABLE_CLAUDE_CODE_PROMPT absent : OpenCode chargera aussi ~\.claude\CLAUDE.md" }

Write-Host "== Instructions et skills"
if (Test-Path (Join-Path $AgenticHome "instructions\AGENTS.md")) { Ok "instructions communes liées" } else { Err "~\.agentic\instructions\AGENTS.md introuvable" }
foreach ($k in "profile", "overlay") {
  $l = Join-Path $AgenticHome $k
  try { $it = Get-Item -LiteralPath $l -Force -ErrorAction Stop } catch { continue }
  if (Test-Path -LiteralPath $l) { Ok "couche $k → $($it.Target)" } else { Err "couche $k : lien cassé" }
}
$skills = Join-Path $UserHome ".claude\skills"
$broken = @(); $count = 0
Get-ChildItem $skills -Force -ErrorAction SilentlyContinue |
  Where-Object { $_.Attributes -band [IO.FileAttributes]::ReparsePoint } |
  ForEach-Object { if (Test-Path (Join-Path $_.FullName "SKILL.md")) { $count++ } else { $broken += $_.Name } }
if ($broken) { Err "skills cassés : $($broken -join ', ') (relance install.ps1)" } else { Ok "$count skill(s) liés et lisibles" }
$cm = Join-Path $UserHome ".claude\CLAUDE.md"
if ((Test-Path $cm) -and (Select-String -Path $cm -Pattern "agentic:begin" -Quiet)) { Ok "bloc géré présent dans ~\.claude\CLAUDE.md" } else { Warn "bloc agentic absent de ~\.claude\CLAUDE.md" }
$ci = Join-Path $CopilotHome "copilot-instructions.md"
if ((Test-Path $ci) -and (Select-String -Path $ci -Pattern "agentic:begin" -Quiet)) { Ok "contexte du poste présent pour Copilot" } else { Warn "contexte du poste absent de $ci" }

Write-Host "== Configurations rendues"
$oc = Join-Path $UserHome ".config\opencode\opencode.jsonc"
if (-not (Test-Path $oc)) { Warn "pas de $oc" } elseif (Json-Ok $oc -Jsonc) { Ok "opencode.jsonc valide" } else { Err "opencode.jsonc invalide" }
if (Test-Path (Join-Path $UserHome ".config\opencode\opencode.json")) { Warn "opencode.json existe aussi : OpenCode le fusionne avec le .jsonc géré, vérifie qu'il ne le contredit pas" }
$cp = Join-Path $CopilotHome "mcp-config.json"
if (Test-Path $cp) { if (Json-Ok $cp) { Ok "Copilot mcp-config.json valide" } else { Err "$cp invalide" } }
$stateFile = Join-Path $AgenticHome "state.json"
if ((Test-Path $stateFile) -and (Get-Command claude -ErrorAction SilentlyContinue)) {
  $managed = @(((Get-Content $stateFile -Raw) | ConvertFrom-Json).mcp.claude)
  if ($managed) {
    $list = (& claude mcp list 2>$null) -join "`n"
    $missing = @($managed | Where-Object { $list -notmatch "(?m)^$([regex]::Escape($_))" })
    if ($missing) { Err "Claude Code : MCP manquants : $($missing -join ', ')" } else { Ok "Claude Code : MCP gérés présents ($($managed -join ', '))" }
  }
}

Write-Host "== Second cerveau"
$V = UserEnv "OBSIDIAN_VAULT"
if (-not $V) { Warn "pas de vault configuré sur ce poste" }
elseif (-not (Test-Path (Join-Path $V ".obsidian"))) { Err "vault $V introuvable ou sans .obsidian\" }
else { Ok "vault $V"; if (-not (Test-Path (Join-Path $V "index.md"))) { Warn "le vault n'a pas d'index.md (méthode LLM Wiki)" } }
$P = UserEnv "MEMPALACE_PALACE_PATH"
if ($P) {
  if (Test-Path $P) { Ok "palace $P" } else { Err "palace $P introuvable" }
  if (-not ((Get-Command mempalace -ErrorAction SilentlyContinue) -or (Get-Command mempalace-mcp -ErrorAction SilentlyContinue))) { Warn "commande mempalace introuvable dans le PATH" }
}

Write-Host "== Harnais"
foreach ($c in "opencode", "claude", "copilot", "code") {
  if (Get-Command $c -ErrorAction SilentlyContinue) { Ok "$c : $((& $c --version 2>$null | Select-Object -First 1))" } else { Write-Host "·  $c non installé" }
}

Write-Host "== Toolbox"
if (Get-Command git -ErrorAction SilentlyContinue) {
  & git -C $Repo rev-parse 2>$null | Out-Null
  if ($LASTEXITCODE -eq 0) {
    if (-not $NoFetch) { & git -C $Repo fetch -q 2>$null }
    $st = (& git -C $Repo status -sb | Select-Object -First 1)
    if ($st -match "behind") { Warn "toolbox en retard : git pull puis relance install.ps1 ($st)" } else { Ok "toolbox à jour ($st)" }
    if (& git -C $Repo status --porcelain) { Warn "modifications locales non commitées dans la toolbox" }
  } else { Warn "toolbox hors Git (installée depuis un zip) : mise à jour = nouveau zip + install.ps1" }
} else { Warn "git absent : toolbox installée depuis un zip ? mise à jour = nouveau zip + install.ps1" }

Write-Host ""
Write-Host "Bilan : $script:Ok ok, $script:Warn avertissement(s), $script:Err erreur(s)."
if ($script:Err) { exit 1 }
