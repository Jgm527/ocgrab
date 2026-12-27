# ocgrab

Copia el **historial completo** de una sesión de opencode que corre en un VPS por SSH y lo deja como texto plano en el portapapeles de Windows y en un `.txt` del Escritorio.

Probado en Windows 11, Windows PowerShell 5.1 y opencode v2.6.0.

## El problema

opencode es un TUI de pantalla completa que usa el **buffer alternativo** del terminal (`ESC[?1049h`). Ese buffer no tiene scrollback:

- `Terminal: Select All` / `Ctrl+Shift+A` copia solo la pantalla visible.
- `Ctrl+C` no sirve: manda una interrupción al proceso.
- Lo que la app pintó antes de la pantalla actual **no existe** en el terminal, así que ningún atajo de VS Code puede recuperarlo.

Además, el export del propio CLI es una proyección resumida:

- `opencode export` no existe como subcomando en v2.6.0.
- `opencode session export <id>` existe, pero omite contenido (en la prueba, incluso el texto de la respuesta del asistente).

## La solución

`ocgrab` se ejecuta en la PowerShell **local**, entra por SSH al VPS y pide los mensajes a la API HTTP del servidor de opencode:

1. Resuelve la sesión (parámetro `-Id` o la más reciente de `opencode session list`).
2. `GET /api/session/<id>/message?limit=200&order=asc` y pagina con `cursor.next`.
3. Se queda solo con las partes `text` de los mensajes `assistant`.
4. Guarda `%USERPROFILE%\Desktop\opencode-AAAA-MM-DD-HHmm.txt` (UTF-8 sin BOM) y lo copia con `Set-Clipboard`.

## Requisitos

- Windows con PowerShell 5.1 o superior.
- Cliente OpenSSH (`ssh.exe`), incluido en Windows 10/11.
- opencode instalado en el VPS y ejecutado en el home del usuario (la función hace `cd ~`; si usas otra ruta, cámbiala en `ocgrab.ps1`).
- Acceso SSH al VPS (se recomienda clave pública).

## Instalación

### 1. Clave SSH y alias

Genera una clave sin passphrase (para que `ocgrab` no pida nada):

```powershell
ssh-keygen -t ed25519 -f "$env:USERPROFILE\.ssh\id_ed25519" -N '""' -C "ocgrab"
```

Instala la clave pública en el VPS (pedirá tu contraseña una vez):

```powershell
Get-Content "$env:USERPROFILE\.ssh\id_ed25519.pub" | ssh usuario@tu-vps "mkdir -p ~/.ssh && printf '\n' >> ~/.ssh/authorized_keys && cat >> ~/.ssh/authorized_keys && chmod 700 ~/.ssh && chmod 600 ~/.ssh/authorized_keys"
```

> En PowerShell no existe la redirección `<`; por eso se usa `Get-Content | ssh`.

Crea o edita `%USERPROFILE%\.ssh\config` (si ya existe, añade el bloque sin tocar lo demás):

```
Host vps
    HostName tu-vps.ejemplo.com
    User tu-usuario
```

### 2. La función en el perfil

```powershell
cd "$env:USERPROFILE\Desktop\ocgrab"
.\install.ps1
```

`install.ps1` añade la función al perfil actual (`$PROFILE`) con copia `.bak` y no duplica si ya existe. También puedes copiar el contenido de `ocgrab.ps1` al final del perfil a mano.

Rutas típicas del perfil:

- Consulta siempre la ruta real con `$PROFILE`; no la hardcodees.
- Windows PowerShell 5.1: `%USERPROFILE%\Documents\WindowsPowerShell\Microsoft.PowerShell_profile.ps1`
- PowerShell 7: `%USERPROFILE%\Documents\PowerShell\Microsoft.PowerShell_profile.ps1`

Los scripts no llevan rutas fijas: usan `$env:USERPROFILE`, `$PROFILE` y `$HOME` del equipo donde se instalan.

Comprueba la política de ejecución con `Get-ExecutionPolicy`. Con `RemoteSigned` o `Unrestricted` el perfil carga. Si está en `Restricted`, pide confirmación al usuario antes de proponer:

```powershell
Set-ExecutionPolicy -Scope CurrentUser RemoteSigned
```

### 3. Uso

```powershell
ocgrab                    # sesion mas reciente del proyecto en ~ del VPS
ocgrab ses_xxxxxxxxxxxx   # sesion concreta
```

Para ver los IDs disponibles:

```powershell
ssh vps "cd ~ && opencode session list"
```

El resultado se copia al portapapeles y se guarda en el Escritorio. El mensaje final (ruta del archivo) sale en verde.

## Detalles técnicos (trampas encontradas)

| Tema | Hallazgo |
|---|---|
| Buffer alternativo | El TUI usa `?1049h`; su historial no está en el terminal. No hay atajo de VS Code que lo recupere. |
| `opencode export` | No existe como subcomando en v2.6.0 (imprime la ayuda general). |
| `opencode session export` | Existe, pero es una proyección resumida; no sirve para leer el historial completo. |
| API completa | `GET /api/session/{id}/message` devuelve los mensajes con sus partes (`content`: texto, razonamiento, herramientas). |
| Límite de página | `limit` máximo aceptado = **200**; el resto se pagina con `cursor.next` (el cursor va en la URL, entre comillas). |
| `--param` | En v2.6.0 la CLI ignora `--param`; los parámetros deben ir en la propia URL. |
| UTF-8 | PowerShell 5.1 decodifica la salida nativa según `[Console]::OutputEncoding`; hay que forzarla a UTF-8 alrededor de `ssh` o se rompen las tildes. |
| Sesiones por proyecto | `opencode session list` solo muestra las sesiones del directorio actual; de ahí el `cd ~`. |
| Redirección `<` | PowerShell la reserva para uso futuro; usa `Get-Content ... | ssh ...`. |

## Verificación

1. Conexión:

```powershell
ssh -o BatchMode=yes vps "hostname; opencode --version"
```

2. Ejecuta `ocgrab` y comprueba que crea el `.txt` y muestra la ruta en verde.

3. Compara el portapapeles con el archivo:

```powershell
$f = Get-ChildItem "$env:USERPROFILE\Desktop\opencode-*.txt" | Sort-Object LastWriteTime -Descending | Select-Object -First 1
$t = [System.IO.File]::ReadAllText($f.FullName, [System.Text.Encoding]::UTF8)
$c = Get-Clipboard -Raw
(($c -replace "`r`n","`n") -eq ($t -replace "`r`n","`n"))   # debe dar True
```

4. Comprueba que el texto contiene la respuesta completa (más de una pantalla) y que los acentos se ven bien (`á`, `ñ`, `¿`).

## Opcional: VS Code

`vscode/keybindings.example.json` contiene dos atajos que complementan el flujo:

- `ctrl+shift+a`: copiar todo el buffer del terminal (útil para comandos normales; no para TUIs).
- `ctrl+p`: reenviar `Ctrl+P` al terminal en vez de abrir el Quick Open de VS Code.

Ojo: `ctrl+shift+a` pisa el atajo interno de opencode «seleccionar hasta el inicio de línea» del input. Si lo usas, cambia el de VS Code a `ctrl+shift+f9`.

`vscode/settings.example.json` contiene:

- `"terminal.integrated.copyOnSelection": true` (**requisito** del flujo): al seleccionar en la terminal se copia solo, así que `Ctrl+Shift+A` (Select All) basta para tener todo el buffer en el portapapeles.
- `"terminal.integrated.scrollback": 10000`: cuántas líneas de historial conserva el terminal.

La cadena de `ctrl+shift+a` mantiene `copySelection` explícito para no depender del timing del evento de selección, y `clearSelection` para deseleccionar.

## Escenario: una sola conexión SSH

`ocgrab` abre conexiones SSH nuevas (2-3 por ejecución) y **no puede reutilizar** la que ya tienes abierta: OpenSSH para Windows no soporta multiplexación (`ControlMaster`). Por tanto:

- Si solo se permite **la conexión ya establecida**, `ocgrab` no sirve.
- Si la **red se corta**, la conexión existente tampoco sigue funcionando: SSH necesita la red para transportar datos; se congela y acaba cayendo. Una conexión "abierta" sin red no puede ejecutar nada.

Si lo que está bloqueado es crear conexiones nuevas pero la sesión actual sigue viva, hazlo todo dentro de ella:

1. Suspende el TUI con `Ctrl+Z` para volver al shell de esa misma conexión.
   - Si el prompt **no vuelve** (opencode intercepta la tecla): sal del TUI con `Ctrl+X` y luego `Q`, y al terminar relánzalo con `opencode -c` (continúa la última sesión; no se pierde nada).
2. Si el prompt vuelve pero el terminal sigue "a pantalla completa" (sin scrollback), ejecuta `tput rmcup` para salir del buffer alternativo.
3. Ejecuta `remote-export.sh` (o pega su contenido en el shell):
   ```bash
   bash remote-export.sh                # sesion mas reciente
   bash remote-export.sh ses_xxx        # sesion concreta
   ```
   Imprime el texto del asistente en el terminal (buffer normal, sin abrir conexiones).
4. En VS Code pulsa `Ctrl+Shift+A`: selecciona todo el buffer (hasta 10000 líneas) y, con `copyOnSelection` activo, se copia solo.
5. Vuelve al TUI con `fg` (o con `opencode -c` si lo cerraste).

`remote-export.sh` requiere `opencode` y `jq` en el VPS. Súbelo al home **mientras tengas conexión** (el `scp` abre una conexión nueva):

```powershell
scp .\remote-export.sh vps:~/remote-export.sh
```

Si no puedes subir el script, ejecuta directamente:

```bash
id=$(opencode session list | awk 'NF{print $1; exit}')
opencode api get "/api/session/$id/message?limit=200&order=asc" | jq -r '.data[] | select(.type=="assistant") | .content[]? | select(.type=="text") | .text'
```

Si quieres que el archivo se cree **solo**, ejecuta en una PowerShell aparte:

```powershell
.\ocwatch.ps1
```

`ocwatch.ps1` vigila el portapapeles y guarda en el Escritorio cualquier texto que contenga el marcador `=== Fin ===` (el que imprime `remote-export.sh`). Después basta con `Ctrl+Shift+A`: el `.txt` aparece sin más pasos. Con `-Marker ''` guarda cualquier cosa que copies (ojo con datos sensibles).

### Guardar el resultado como archivo en el host

La conexión SSH solo transporta texto: no hay forma de que el VPS escriba un archivo directamente en tu PC a través de un shell ya abierto. Tras `Ctrl+Shift+A`, guarda el portapapeles en el host con:

```powershell
Get-Clipboard -Raw | Set-Content "$env:USERPROFILE\Desktop\historial-opencode.txt" -Encoding UTF8
```

Si necesitas transferir el archivo real (no texto pegado) por la misma conexión, la opción clásica es **ZMODEM**: `sz archivo` en el VPS con una extensión ZMODEM en VS Code. Requiere instalar la extensión y `lrzsz` en el VPS.

## Estructura

```
ocgrab/
├── README.md
├── AGENTS.md
├── ocgrab.ps1
├── install.ps1
├── remote-export.sh
├── ocwatch.ps1
└── vscode/
    ├── keybindings.example.json
    └── settings.example.json
```

## Limitaciones

- Solo extrae el texto del asistente; el razonamiento y las tool calls se descartan (se pueden añadir en `ocgrab.ps1`).
- Asume el alias SSH `vps` y que opencode corre en `~` del VPS.
- Depende de la API del servidor de opencode; si cambia entre versiones, consulta `/openapi.json`.
- El JSON de la API viaja por SSH, pero no se guarda: se parsea al vuelo y solo persiste el texto.

## Licencia

MIT. Ver [LICENSE](LICENSE).
