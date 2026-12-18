# instalar-skill-diagramas.ps1
# Baixa a skill diagram-design de cathrynlavery/diagram-design (licença MIT) e copia para .claude/skills/.
# A skill não é versionada neste repositório: fica só na máquina, como as demais skills de terceiros.
# Uso (na raiz do repositório):  powershell -ExecutionPolicy Bypass -File scripts\instalar-skill-diagramas.ps1

$ErrorActionPreference = 'Stop'
$repo   = 'https://github.com/cathrynlavery/diagram-design.git'
$commit = 'f2013f5efdaedc65706aaf4fecedce7687c1223e'   # versão 2.6.262, revisada em 2026-12-17
$skill  = 'diagram-design'

$raiz    = Split-Path -Parent $PSScriptRoot
$destino = Join-Path $raiz '.claude\skills'
$alvo    = Join-Path $destino $skill
$tmp     = Join-Path $env:TEMP ('diagram-design-' + [guid]::NewGuid())

git clone --quiet $repo $tmp
git -C $tmp checkout --quiet $commit

New-Item -ItemType Directory -Force -Path $destino | Out-Null
if (Test-Path $alvo) { Remove-Item -Recurse -Force $alvo }
Copy-Item -Recurse (Join-Path $tmp "skills\$skill") $alvo
Remove-Item -Recurse -Force $tmp

if (-not (Test-Path (Join-Path $alvo 'SKILL.md'))) { throw "SKILL.md não encontrado em $alvo" }
Write-Host "Instalada: $skill em $alvo (versão $commit)."
