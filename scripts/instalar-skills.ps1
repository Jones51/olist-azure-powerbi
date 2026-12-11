# instalar-skills.ps1
# Baixa as skills de Power BI de lukasreese/powerbi-claude-skills e copia para .claude/skills/.
# As skills não são versionadas neste repositório porque o projeto de origem não declara licença.
# Uso (na raiz do repositório):  powershell -ExecutionPolicy Bypass -File scripts\instalar-skills.ps1

$ErrorActionPreference = 'Stop'
$repo   = 'https://github.com/lukasreese/powerbi-claude-skills.git'
$commit = 'e86762841f39710209394b5461870b57d1c6faf9'   # versão revisada em 2026-12-10
$skills = @('pbi-requirements-gathering', 'pbir-report-builder', 'pbip-dependency-analyzer')

$raiz    = Split-Path -Parent $PSScriptRoot
$destino = Join-Path $raiz '.claude\skills'
$tmp     = Join-Path $env:TEMP ('pbi-skills-' + [guid]::NewGuid())

git clone --quiet $repo $tmp
git -C $tmp checkout --quiet $commit

New-Item -ItemType Directory -Force -Path $destino | Out-Null
foreach ($s in $skills) {
    $alvo = Join-Path $destino $s
    if (Test-Path $alvo) { Remove-Item -Recurse -Force $alvo }
    Copy-Item -Recurse (Join-Path $tmp $s) $alvo
    Get-ChildItem $alvo -Filter *.skill -Recurse | Remove-Item -Force   # pacotes zip duplicados
    Write-Host "Instalada: $s"
}
Remove-Item -Recurse -Force $tmp
Write-Host "Pronto. Skills em $destino (versão $commit)."
