# Instala la funcion ocgrab en el perfil de PowerShell, con copia de seguridad.
[CmdletBinding()]
param(
    [string]$ProfilePath = $PROFILE
)

$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$src = Join-Path $here 'ocgrab.ps1'
if (-not (Test-Path -LiteralPath $src)) { throw "No encuentro ocgrab.ps1 junto a este script." }
$func = Get-Content -LiteralPath $src -Raw

if (Test-Path -LiteralPath $ProfilePath) {
    $current = Get-Content -LiteralPath $ProfilePath -Raw
    if ($current -match '(?m)^function\s+ocgrab\b') {
        Write-Host "ocgrab ya esta instalado en: $ProfilePath" -ForegroundColor Yellow
        return
    }
    $bak = "$ProfilePath.bak"
    if (Test-Path -LiteralPath $bak) { $bak = "$ProfilePath." + (Get-Date -Format 'yyyyMMdd-HHmmss') + ".bak" }
    Copy-Item -LiteralPath $ProfilePath -Destination $bak
    Write-Host "Copia de seguridad del perfil: $bak"
}
else {
    $dir = Split-Path -Parent $ProfilePath
    if ($dir -and -not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir | Out-Null }
    Write-Host "El perfil no existia; se creara: $ProfilePath"
}

$nl = "`r`n"
[System.IO.File]::AppendAllText($ProfilePath, $nl + $nl + $func + $nl, (New-Object System.Text.UTF8Encoding($false)))
Write-Host "Instalado. Abre una PowerShell nueva y ejecuta: ocgrab" -ForegroundColor Green
