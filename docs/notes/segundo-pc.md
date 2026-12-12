# Cacheta em outro PC

Para jogar a Cacheta online, todos na sala precisam do mod, na mesma versão.

## Instalar

1. No PC principal, gere o pacote: `powershell -NoProfile -File tools/pack.ps1`. Ele fica em
   `dist/Cacheta-mod.zip`.
2. No outro PC, ache a pasta `Win64` do jogo: na Steam, clique com o botão direito em Capote, depois em
   Gerenciar e em Procurar arquivos locais. Lá dentro, abra `Capote\Binaries\Win64`.
3. Extraia o zip **dentro dessa pasta `Win64`**. O `dwmapi.dll` fica ao lado do executável do jogo, e a
   pasta `ue4ss` também.

O pacote leva o UE4SS e um `mods.txt` só com a Cacheta. Se o outro PC já tem o UE4SS com outros mods, não
sobrescreva o `mods.txt` dele: só acrescente a linha `Cacheta : 1`.

## Conferir

Abra o jogo e feche. Em `Win64\ue4ss\Cacheta.log`, deve haver a linha `Cacheta carregado`. Sem essa linha, o
mod não carregou: confira se o `dwmapi.dll` ficou na pasta `Win64`, e não numa subpasta.

## Tirar

Apague o `dwmapi.dll` da pasta `Win64` e a pasta `ue4ss`. O jogo volta ao normal.
