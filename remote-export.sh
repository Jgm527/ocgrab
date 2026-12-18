#!/usr/bin/env bash
# Exporta el texto del asistente de una sesion de opencode usando SOLO la
# conexion SSH ya abierta: se ejecuta en el propio VPS, no abre conexiones.
#
# Uso:
#   bash remote-export.sh                  # sesion mas reciente del proyecto en ~
#   bash remote-export.sh <session-id>      # sesion concreta
#   bash remote-export.sh <session-id> /ruta/proyecto
#
# Requiere: opencode y jq en el VPS.
set -euo pipefail

command -v opencode >/dev/null 2>&1 || { echo "Error: opencode no esta en PATH." >&2; exit 1; }
command -v jq >/dev/null 2>&1 || { echo "Error: se necesita jq." >&2; exit 1; }

id="${1:-}"
dir="${2:-$HOME}"

cd "$dir"

if [ -z "$id" ]; then
    id=$(opencode session list | awk 'NF { print $1; exit }')
fi

if [ -z "$id" ]; then
    echo "No hay ninguna sesion en $dir" >&2
    exit 1
fi

echo "=== Sesion: $id ===" >&2

path="/api/session/$id/message?limit=200&order=asc"
while [ -n "$path" ]; do
    resp=$(opencode api get "$path")
    printf '%s' "$resp" | jq -r '.data[] | select(.type=="assistant") | .content[]? | select(.type=="text") | .text'
    cursor=$(printf '%s' "$resp" | jq -r '.cursor.next // empty')
    if [ -n "$cursor" ]; then
        path="/api/session/$id/message?cursor=$cursor"
    else
        path=""
    fi
done

echo "=== Fin ===" >&2
