#!/usr/bin/env bash
# Menu de modos pelo console do CachetaDev (precisa de "CachetaDev : 1" no mods.txt).
# Uso: source tools/menu.sh; open; click tDomino; confirm; play; st
#   tDomino = bloco da Cacheta; tSinuca, tTruco, tBetejack... = os outros blocos
TOOLS="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RUN="$TOOLS/run.sh"
LOGF="$TOOLS/../../../Cacheta.log"
r(){ "$RUN" | grep -v '^== ok=true' ; }
open(){ echo 'FindFirstOf("CapoteRiveFrontend"):OpenPicker()' | r; sleep 1; }
click(){ printf 'local t = FindFirstOf("CapoteRiveFrontend").PickerVM["%s"]; local o = {}; t:GetNumberValue("clicks", o); t:SetNumberValue("clicks", o.OutNumber + 1)' "$1" | r; sleep 0.8; }
btn(){ printf 'local b = FindFirstOf("CapoteRiveFrontend").%s; local o = {}; b:GetNumberValue("clicks", o); b:SetNumberValue("clicks", o.OutNumber + 1)' "$1" | r; sleep 1.5; }
confirm(){ btn "PickerVM.ConfirmButton"; }
cancel(){ btn "PickerVM.Cancel"; }
play(){ btn "MenuVM.Play"; }
st(){ "$RUN" <<'LUA' | grep -v '^== ok=true' | tr '\n' ' '; echo
local fe = FindFirstOf("CapoteRiveFrontend")
local js = fe:ValidationState():ToString()
local o = {}; fe.MenuVM:GetStringValue("modeTitle", o)
p("selecao=" .. (js:match('"selection_mode": "([^"]*)"') or "?"), "tela=" .. (js:match('"screen": (%d+)') or "?"), "21aberto=" .. (js:match('"bj_start_open": (%a+)') or "?"), "fila=" .. (js:match('"queue_state": "([^"]*)"') or "?"), "cartao=" .. o.OutString:ToString())
LUA
}
newlog(){ tail -n +$((${1:-0}+1)) "$LOGF"; }
