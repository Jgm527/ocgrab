# ocgrab: exporta una sesion de opencode del VPS, la guarda en el Escritorio y la copia al portapapeles.
# Adapta si hace falta: el alias SSH ("vps") y el directorio remoto ("~") en las lineas ssh vps ... de abajo.
function ocgrab {
    [CmdletBinding()]
    param(
        [Parameter(Position = 0)]
        [string]$Id
    )

    if ($Id -and $Id -notmatch '^[A-Za-z0-9_-]+$') {
        Write-Host "Error: ID de sesion no valido." -ForegroundColor Red
        return
    }

    $prevEnc = [Console]::OutputEncoding
    try {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8

        if (-not $Id) {
            $list = ssh vps "cd ~ && opencode session list"
            if ($LASTEXITCODE -ne 0 -or -not $list) { throw "No se pudo conectar al VPS. Comprueba 'ssh vps'. Si solo tienes una conexion SSH ya abierta, usa remote-export.sh dentro de ella (ver README)." }
            $first = $list | Where-Object { $_ -match '\S' } | Select-Object -First 1
            $Id = ($first -split "`t")[0].Trim()
            if (-not $Id) { throw "No hay ninguna sesion en el proyecto del VPS." }
        }

        # La API devuelve el historial completo (texto, razonamiento y partes de herramientas);
        # `opencode session export` solo devuelve una proyeccion resumida.
        # Nota: en v2.6.0 los parametros deben ir en la URL; --param se ignora.
        $limit = 200
        $all = New-Object System.Collections.ArrayList
        $path = "/api/session/$Id/message?limit=$limit&order=asc"
        $pages = 0
        while ($path -and $pages -lt 50) {
            $lines = ssh vps "cd ~ && opencode api get '$path'"
            if ($LASTEXITCODE -ne 0 -or -not $lines) { throw "La API de opencode fallo en el VPS (ID: $Id)." }
            $resp = ($lines -join "`n") | ConvertFrom-Json
            foreach ($msg in $resp.data) { [void]$all.Add($msg) }
            $cursor = $resp.cursor.next
            if ($cursor -and $cursor -notmatch '^[A-Za-z0-9+/=_-]+$') { throw "Cursor de paginacion no valido." }
            $path = if ($cursor) { "/api/session/$Id/message?cursor=$cursor" } else { $null }
            $pages++
        }

        $texts = New-Object System.Collections.ArrayList
        foreach ($msg in $all) {
            if ($msg.type -eq 'assistant' -and $msg.content) {
                foreach ($p in $msg.content) {
                    if ($p.type -eq 'text' -and $p.text) { [void]$texts.Add($p.text.TrimEnd()) }
                }
            }
        }
        $transcript = ($texts -join "`n`n").Trim()
    }
    catch {
        Write-Host "Error: $($_.Exception.Message)" -ForegroundColor Red
        return
    }
    finally {
        [Console]::OutputEncoding = $prevEnc
    }

    if ([string]::IsNullOrWhiteSpace($transcript)) {
        Write-Host "Error: la exportacion esta vacia; no se ha tocado el portapapeles." -ForegroundColor Red
        return
    }

    $desktop = Join-Path $env:USERPROFILE 'Desktop'
    $stamp = Get-Date -Format 'yyyy-MM-dd-HHmm'
    $file = Join-Path $desktop "opencode-$stamp.txt"
    $n = 2
    while (Test-Path -LiteralPath $file) {
        $file = Join-Path $desktop "opencode-$stamp-$n.txt"
        $n++
    }

    [System.IO.File]::WriteAllText($file, $transcript, (New-Object System.Text.UTF8Encoding($false)))
    Set-Clipboard -Value $transcript
    Write-Host "Sesion $Id copiada al portapapeles y guardada en: $file" -ForegroundColor Green
}
