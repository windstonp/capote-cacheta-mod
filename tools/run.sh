#!/usr/bin/env bash
# Uso: run.sh arquivo.lua  (ou codigo via stdin). Envia ao CachetaDev e imprime o resultado.
D="E:/steam/steamapps/common/Capote/Capote/Binaries/Win64/ue4ss/dev"
rm -f "$D/out.txt"
if [ -n "$1" ]; then cp "$1" "$D/cmd.tmp"; else cat > "$D/cmd.tmp"; fi
mv "$D/cmd.tmp" "$D/cmd.lua"
for i in $(seq 1 120); do [ -f "$D/out.txt" ] && { cat "$D/out.txt"; echo; exit 0; }; sleep 0.25; done
echo "TIMEOUT (jogo nao respondeu)"; exit 1
