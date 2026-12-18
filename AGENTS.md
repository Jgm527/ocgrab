# Guía para agentes

Objetivo: dejar funcionando `ocgrab` en un Windows nuevo para copiar el historial completo de opencode que corre en un VPS por SSH.

Lee `README.md` para el contexto. Este archivo es el checklist que debes seguir con el usuario.

## Antes de tocar nada

Pide los datos que falten **de uno en uno** y no inventes ninguno:

1. Host/IP y usuario SSH del VPS.
2. Ruta del proyecto donde se ejecuta opencode en el VPS (si es el home, usa `cd ~`).
3. Si la conexión usa clave SSH o contraseña. Si es contraseña, ofrece generar una clave `ed25519` y espera su aprobación.
4. Si quiere los atajos de VS Code (`vscode/keybindings.example.json`) y el requisito `terminal.integrated.copyOnSelection` (`vscode/settings.example.json`).

## Comprueba el entorno

- `ssh -V`: cliente OpenSSH disponible.
- `$PSVersionTable`, `$PROFILE`, `Get-ExecutionPolicy`.
- Si existe `%USERPROFILE%\.ssh\config`: respétalo, añade o reutiliza el alias `vps` sin borrar entradas y haz copia `.bak` si lo modificas.

## Pasos

1. Crea el alias `vps` en `~/.ssh/config` (`HostName` y `User`).
2. Si el usuario acepta la clave, genera `ed25519` en `$env:USERPROFILE\.ssh` y dale el comando exacto para instalar la pública en el VPS. Ese comando lo ejecuta él: pide su contraseña una vez y no la guardes ni la pidas tú. **Espera a que confirme que ya está instalada** antes de continuar.
3. Verifica la conexión no interactiva: `ssh -o BatchMode=yes vps "hostname"`.
4. En el VPS, solo lectura: `opencode --version`, `opencode export --help`, `opencode session export --help` y `opencode session list`. No modifiques su configuración.
5. Instala la función: `.\install.ps1` (o copia `ocgrab.ps1` al final del perfil, con copia de seguridad).
6. Verifica en una PowerShell nueva: `ocgrab` y compara archivo, portapapeles y acentos como indica el README.

## Reglas

- No guardes contraseñas en archivos ni en la función.
- Usa siempre `$env:USERPROFILE`, `$HOME` y `$PROFILE` del equipo donde se instala; no asumas rutas, usuarios ni alias de otra máquina.
- La única acción manual del usuario es mover la clave SSH pública al VPS: indícala cuando haga falta y espera su confirmación.
- No pidas permisos de administrador; no instales software sin aprobación.
- No toques el VPS más allá de leer/exportar sesiones.
- No uses combinaciones con `Ctrl+Alt`.
- Distingue los fallos:
  - Buffer alternativo del TUI → copiar la pantalla pasada es imposible; usa la API/export.
  - Tildes rotas → fuerza `[Console]::OutputEncoding` a UTF-8 alrededor de `ssh`.
  - Faltan mensajes → página con `cursor.next` (máximo 200 por página).
  - Filtros ignorados → en v2.6.0 pon los parámetros en la URL, no con `--param`.

## Escenario de una sola conexión

Si el usuario indica que no se pueden abrir conexiones nuevas y solo dispone de la sesión SSH ya abierta:

- No intentes usar `ocgrab`: abre conexiones nuevas y OpenSSH de Windows no multiplexa.
- Copia antes `remote-export.sh` al home del VPS mientras haya conexión: `scp .\remote-export.sh vps:~/remote-export.sh`.
- Usa la ruta in-session: suspender el TUI (`Ctrl+Z`); si no vuelve el prompt, cerrar con `Ctrl+X Q` y relanzar luego con `opencode -c`; si el terminal sigue en pantalla alternativa, `tput rmcup`; ejecutar `remote-export.sh`; copiar con `Ctrl+Shift+A`. Si el usuario quiere el archivo automatico en el host, `ocwatch.ps1` en otra PowerShell guarda lo copiado.
- Si la red está cortada, la conexión existente tampoco funciona; no prometas que seguirá viva.

## Criterio de éxito

`ocgrab` produce un `.txt` con la respuesta del asistente completa (más que una pantalla), acentos correctos y el mismo contenido en el portapapeles.
