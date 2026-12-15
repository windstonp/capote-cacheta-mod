# Cacheta em outro PC

Para jogar a Cacheta online, todos na sala precisam do mod, na mesma versão.

## Instalar

1. No PC principal, gere o pacote: `powershell -NoProfile -File tools/pack.ps1`. Ele fica em
   `dist/Cacheta-mod.zip` e leva, na raiz, o `Cacheta-LEIA-ME.txt` (de `docs/LEIA-ME.txt`) com estes
   passos para quem recebe.
2. No outro PC, ache a pasta `Win64` do jogo: na Steam, clique com o botão direito em Capote, depois em
   Gerenciar e em Procurar arquivos locais. Lá dentro, abra `Capote\Binaries\Win64`.
3. Extraia o zip **dentro dessa pasta `Win64`**. O `dwmapi.dll` fica ao lado do executável do jogo, e a
   pasta `ue4ss` também.

O pacote leva o UE4SS e um `mods.txt` só com a Cacheta. Se o outro PC já tem o UE4SS com outros mods, não
sobrescreva o `mods.txt` dele: só acrescente a linha `Cacheta : 1`.

## Conferir

Abra o jogo e feche. Em `Win64\ue4ss\Cacheta.log`, deve haver a linha `Cacheta carregado`. Sem essa linha, o
mod não carregou: confira se o `dwmapi.dll` ficou na pasta `Win64`, e não numa subpasta.

## Atualizar

Quando vier um pacote novo, apague a pasta `Win64\ue4ss\Mods\Cacheta` e extraia o zip novo do mesmo jeito. Os
dois PCs precisam estar com o mesmo pacote: a sala compara a versão do mod.

## Jogar junto

1. Cada PC entra com uma conta Steam diferente.
2. No PC principal, abra SALAS e depois CRIAR BAR. Em "Modo de Jogo", escolha **Cacheta**. Ligue "Bar com senha"
   e ponha uma senha. Se marcar "Só para amigos", as duas contas precisam ser amigas na Steam. Aperte CRIAR BAR e
   anote o código da sala.
3. No outro PC, abra SALAS e entre pelo código (ou pelo convite da Steam), com a senha.
4. Na sala, os dois apertam PRONTO, e quem criou aperta COMEÇAR.

`powershell -NoProfile -File tools/pack.ps1 -Dev` gera `dist/Cacheta-mod-dev.zip`, igual mas com `CachetaDev : 1` no
`mods.txt` (só a linha; o console de desenvolvimento não vai). Com `CachetaDev : 1` no `mods.txt` do PC principal, o log do outro PC chega sozinho ao principal, como
`Win64\ue4ss\Cacheta-<número>.log`, enquanto os dois estão na sala ou na mesa. Sem isso, mande o
`Win64\ue4ss\Cacheta.log` do outro PC.

## Tirar

Apague o `dwmapi.dll` da pasta `Win64`, a pasta `ue4ss` e o `Cacheta-LEIA-ME.txt`. O jogo volta ao normal.
