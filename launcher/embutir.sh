#!/bin/bash
# Embute uma versao do jogo dentro do launcher, para ele ja abrir com o jogo instalado.
# Uso: ./embutir.sh <zip do jogo> <versao> <executavel> [formato_saves]
# Ex.: ./embutir.sh ~/Blocoverso-0.5-linux.zip 0.5 Blocoverso.x86_64 2
# Gera embutido/jogo.zip e embutido/lista.json (ignorados pelo git).
# Rode antes de exportar o launcher: o export leva a pasta embutido/ junto.
set -e
if [ "$#" -lt 3 ]; then
	echo "uso: $0 <zip do jogo> <versao> <executavel> [formato_saves]"
	exit 1
fi
ZIP="$1"
VERSAO="$2"
EXE="$3"
FORMATO="${4:-2}"
DIR="$(cd "$(dirname "$0")" && pwd)/embutido"
mkdir -p "$DIR"
cp "$ZIP" "$DIR/jogo.zip"
SHA=$(sha256sum "$DIR/jogo.zip" | cut -d' ' -f1)
python3 - "$DIR/lista.json" "$VERSAO" "$EXE" "$SHA" "$FORMATO" <<'PY'
import json, sys
dest, versao, exe, sha, formato = sys.argv[1:6]
lista = {
    "novidades": [],
    "versoes": [{
        "versao": versao,
        "nome": "Blocoverso " + versao,
        "url": "embutido",
        "sha256": sha,
        "exe": exe,
        "formato_saves": int(formato),
    }],
}
json.dump(lista, open(dest, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
PY
echo "embutido: versao $VERSAO, sha256 $SHA"
