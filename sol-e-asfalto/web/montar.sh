#!/bin/bash
# Exporta a versao de navegador e monta a pasta exportado/pagina (motor em partes de ate 24 MB).
set -e
cd "$(dirname "$0")/.."
mkdir -p exportado/web exportado/pagina; touch exportado/.gdignore
godot --headless --export-release "Web" exportado/web/sol.html > exportado/web.log 2>&1
rm -f exportado/pagina/*
cp exportado/web/sol.js exportado/web/sol.audio.worklet.js exportado/web/sol.audio.position.worklet.js web/capa.jpg exportado/pagina/
head -c 24000000 exportado/web/sol.wasm > exportado/pagina/motor-1.bin
tail -c +24000001 exportado/web/sol.wasm > exportado/pagina/motor-2.bin
cp exportado/web/sol.pck exportado/pagina/cidade.bin
W=$(stat -c %s exportado/web/sol.wasm); P=$(stat -c %s exportado/web/sol.pck)
sed "s/__TOTAL__/$((W+P))/; s/__TAM__/{\"sol.wasm\": $W, \"sol.pck\": $P}/" web/index.html > exportado/pagina/index.html
cat exportado/pagina/motor-?.bin | cmp - exportado/web/sol.wasm && ls -la exportado/pagina
