# ocwatch: guarda automaticamente en el Escritorio el texto que copies al
# portapapeles. Por defecto solo guarda si contiene el marcador que imprime
# remote-export.sh ("=== Fin ==="), para no capturar copias ajenas.
#
# Uso: .\ocwatch.ps1        (Ctrl+C para parar)
#      .\ocwatch.ps1 -Marker ''   # guardar cualquier cosa que copies
[CmdletBinding()]
param(
    [string]$OutDir = (Join-Path $env:USERPROFILE 'Desktop'),
    [string]$Marker = '=== Fin ===',
    [int]$IntervalMs = 750,
    [int]$MaxFiles = 0
)

if (-not (Test-Path -LiteralPath $OutDir)) { New-Item -ItemType Directory -Path $OutDir | Out-Null }

function Read-Clip {
    try { return Get-Clipboard -Raw } catch { return $null }
}

$last = Read-Clip
Write-Host "Vigilando el portapapeles en $OutDir (Ctrl+C para parar)..." -ForegroundColor Cyan
$count = 0
while ($MaxFiles -le 0 -or $count -lt $MaxFiles) {
    Start-Sleep -Milliseconds $IntervalMs
    $cur = Read-Clip
    if ($null -eq $cur -or $cur -eq $last -or [string]::IsNullOrWhiteSpace($cur)) { continue }
    $last = $cur
    if ($Marker -and -not $cur.Contains($Marker)) { continue }
    $file = Join-Path $OutDir ("opencode-clip-" + (Get-Date -Format 'yyyy-MM-dd-HHmmss-fff') + ".txt")
    [System.IO.File]::WriteAllText($file, $cur, (New-Object System.Text.UTF8Encoding($false)))
    Write-Host "Guardado: $file" -ForegroundColor Green
    $count++
}
