#!/usr/bin/env bash
# ============================================================================
# Frutuoso HUB — sync com o workspace do Real
# Copia os arquivos do repo para o workspace do executor, para que o script
# em jogo consiga ler com readfile("FrutuosoHUB/<arquivo>").
#
# Uso:  bash tools/sync_real.sh          (roda de qualquer pasta)
#       REAL_WORKSPACE="D:/Outro" bash tools/sync_real.sh
# ============================================================================
set -e

REPO="$(cd "$(dirname "$0")/.." && pwd)"
BASE="${REAL_WORKSPACE:-/c/Users/Frutuoso/AppData/Local/Real/workspace}"
DEST="$BASE/FrutuosoHUB"

mkdir -p "$DEST/games"

for f in Loader.lua Dispatcher.lua Library.lua Example.lua UIKit.luau; do
    if [ -f "$REPO/$f" ]; then
        cp "$REPO/$f" "$DEST/$f"
    fi
done

if [ -d "$REPO/examples" ]; then
    mkdir -p "$DEST/examples"
    shopt -s nullglob
    for f in "$REPO"/examples/*.luau; do
        cp "$f" "$DEST/examples/"
    done
    shopt -u nullglob
fi

if [ -d "$REPO/games" ]; then
    shopt -s nullglob
    for f in "$REPO"/games/*.lua; do
        cp "$f" "$DEST/games/"
    done
    shopt -u nullglob
fi

echo "synced -> $DEST"
ls -1 "$DEST" "$DEST/games" 2>/dev/null | head -30
