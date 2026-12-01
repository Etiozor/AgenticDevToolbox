<#
.SYNOPSIS
  Zippe chaque skill pour un téléversement sur claude.ai (app web/desktop), qui ne lit pas
  ~\.claude\skills. Source unique : le dépôt. Sortie : dist\claude-ai-skills\<nom>.zip
.EXAMPLE
  .\scripts\package-skills.ps1
  .\scripts\package-skills.ps1 -ProfileName client-a -Overlay D:\client-a-agentic
#>
param([string]$ProfileName = "", [string]$Overlay = "")
$ErrorActionPreference = "Stop"
$Repo = (Resolve-Path "$PSScriptRoot\..").Path
$Out = Join-Path $Repo "dist\claude-ai-skills"
$layers = @(Join-Path $Repo "vault")
if ($ProfileName -and (Test-Path (Join-Path $Repo "profiles\$ProfileName"))) { $layers += Join-Path $Repo "profiles\$ProfileName" }
if ($Overlay) { $layers += (Resolve-Path $Overlay).Path }
if (Test-Path $Out) { Remove-Item $Out -Recurse -Force }
New-Item -ItemType Directory -Force $Out | Out-Null
$skills = [ordered]@{}
foreach ($l in $layers) {   # une couche haute remplace un skill du même nom
  $sd = Join-Path $l "skills"
  if (-not (Test-Path $sd)) { continue }
  Get-ChildItem $sd -Directory | Where-Object { Test-Path (Join-Path $_.FullName "SKILL.md") } |
    ForEach-Object { $skills[$_.Name] = $_.FullName }
}
foreach ($name in $skills.Keys) {
  $zip = Join-Path $Out "$name.zip"
  Compress-Archive -Path $skills[$name] -DestinationPath $zip -Force
  Write-Host "📦 $zip"
}
Write-Host "$($skills.Count) skill(s) prêts à téléverser sur claude.ai (Réglages → Capacités → Skills)."
