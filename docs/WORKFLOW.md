# Frutuoso HUB — Workflow de desenvolvimento (script de jogo)

Este é o ciclo usado para criar, executar, testar e publicar os scripts do
Frutuoso HUB (Loader, Dispatcher, Library e os scripts em `games/`).

Fonte de verdade é o **repo** (`C:\Users\Frutuoso\Documents\FrutuosoHUB`).
Nada é editado dentro do jogo: o jogo só recebe cópias (sync) e roda.

## 0. Preparação (uma vez por sessão)

1. Cliente Roblox aberto no jogo, com o Real injetado:
   - `mcp__real__list_clients` → `responsive: true`, `hasCharacter: true`.
   - `mcp__real__get_game_info` → placeId, placeVersion e o resumo da memória do jogo
     (o `remember_game` guarda os achados: remotes, configs, remotes que funcionam, etc.).
2. Se a memória estiver vazia para o jogo: `recall_game_memory`, e se for pesquisar
   scripts: `mcp__real__build_script_index` (510 scripts, ~7 MB, instantâneo aqui).
3. Antes de escrever Luau não trivial: `mcp__real__check_script` (lint/type-check).

## 1. Ciclo por mudança (edit → sync → compile check → reload → test → commit)

1. **Editar** no repo (`git pull` antes se for o caso).
2. **Sync** para o workspace do Real:
   ```bash
   cd /c/Users/Frutuoso/Documents/FrutuosoHUB && bash tools/sync_real.sh
   ```
   Isso copia `Loader.lua`, `Dispatcher.lua`, `Library.lua`, `Example.lua` e
   `games/*.lua` para `C:\Users\Frutuoso\AppData\Local\Real\workspace\FrutuosoHUB\`
   (o jogo lê com `readfile("FrutuosoHUB/...")`).
3. **Compile check** (pega erro de sintaxe antes de derrubar o menu):
   ```lua
   -- mcp__real__eval
   local src = readfile("FrutuosoHUB/games/blade_odyssey.lua")
   local chunk, err = loadstring(src, "=BladeOdyssey")
   return chunk and ("ok " .. #src) or ("ERR " .. tostring(err))
   ```
   (ou `mcp__real__check_script` com o conteúdo do arquivo).
4. **Executar em jogo**:
   - Loader: `loadstring(readfile("FrutuosoHUB/Loader.lua"), "=FrutuosoLoader")()`
   - Dispatcher: `loadstring(readfile("FrutuosoHUB/Dispatcher.lua"), "=FrutuosoDispatcher")()`
   - Example/Library: `loadstring(readfile("FrutuosoHUB/Example.lua"), "=Ex")()`
   - Script de jogo (persistente): `mcp__real__live_reload` com
     `label = "BladeOdyssey"` e `filePath = "C:/Users/Frutuoso/AppData/Local/Real/workspace/FrutuosoHUB/games/blade_odyssey.lua"`
     (ou `loadstring(readfile("FrutuosoHUB/games/blade_odyssey.lua"), "=BladeOdyssey")()` no eval).
     `live_reload` derruba a instância anterior antes de carregar (nunca re-`execute`
     um script que já está rodando, senão empilha dois menus e dois loops).
5. **Teste headless** (o jeito que não depende de clicar no menu):
   - Todo script de jogo expõe um `BindableFunction` de controle dentro de um
     `ScreenGui` com `ResetOnSpawn = false` (ex.: `FrutuosoBladeControl`), com
     comandos que retornam tabelas simples: `Status`, `Catalog`, `Select`,
     `Configure`, `Start`, `Pause`, `Unload` (cada um devolve `{ok=..., ...}` e
     nunca erro — `pcall` por dentro).
   - O teste é um `mcp__real__eval` que acha o controle em `gethui()`/`PlayerGui`,
     invoca comandos e confere números reais:
     ```lua
     local gui = gethui():FindFirstChild("FrutuosoBladeState") or game.Players.LocalPlayer.PlayerGui:FindFirstChild("FrutuosoBladeState")
     local c = gui and gui:FindFirstChild("FrutuosoBladeControl")
     if not c then return "controle ausente" end
     local before = game.Players.LocalPlayer.Stats.Gold.Value
     c:Invoke("Select", "Redmane")
     local r = c:Invoke("Start")
     local t0 = os.clock()
     while os.clock() - t0 < 25 do task.wait(0.25) end
     local st = c:Invoke("Status")
     c:Invoke("Pause")
     return string.format("start=%s now=%s goldΔ=%d", tostring(r.ok), tostring(st and st.ok), game.Players.LocalPlayer.Stats.Gold.Value - before)
     ```
   - Esperas longas → `start_job` + `await_job` (não deixar `eval` aberto).
   - Depois do teste: `mcp__real__get_console_output` com `severity: "errors"`
     (o `execute`/`eval` só pega erro de startup).
6. **Verificação visual** (quando a mudança é de UI):
   - `mcp__real__eval` medindo geometria (AbsolutePosition/AbsoluteSize, cores) — número,
     não adjetivo;
   - print da janela via Python/ctypes `PrintWindow` + `vision_analyze` (skill
     `roblox:real-mcp` → `references/ui-screenshot-parity.md`).
7. **Regressão**: antes de commitar mudança em Loader/Dispatcher/Library, rodar
   de novo o fluxo afetado (ex.: key válida/inválida, tela não suportada,
   Example da Library) — no mínimo os testes que já passaram antes.
8. **Commit + push**:
   ```bash
   cd /c/Users/Frutuoso/Documents/FrutuosoHUB
   git add -A && git -c user.name="Nickolas Frutuoso" -c user.email="noliardkz@gmail.com" commit -m "Loader: ..."
   GIT_TERMINAL_PROMPT=0 timeout 60 git push origin main
   ```
   - Atualizar `docs/superpowers/specs/2026-12-20-key-system-design.md` (seção
     `Ajustes N`) e o `README.md` quando o comportamento mudar.
   - Se aprendeu algum detalhe do jogo que a próxima sessão precisa saber:
     `mcp__real__remember_game`.
9. **Limpeza**: ao terminar, derrubar o que ficou de teste (Destroy dos ScreenGuis
   de teste, `Unload` do script) e deixar o cliente num estado previsível.

## 2. Regras de ouro para o script de jogo (`games/*.lua`)

- UI: usar a **Library do Frutuoso HUB** (mesma paleta/fontes/estilo do Example.lua);
  não construir menus com `Instance.new` na mão. A janela abre com
  `Library:CreateWindow{...}` e o Unload destroi a janela e a Library
  (`getgenv().FrutuosoGetLibrary()` é getter, não tabela).
- Script de jogo é carregado pelo Dispatcher (fluxo: Loader valida a key →
  Dispatcher baixa `games/blade_odyssey.lua` e roda com `loadstring`).
  Não recarregar a Library por dentro do script de jogo se ela já está carregada —
  pedir a instância via `getgenv().FrutuosoGetLibrary()`.
- Nada de loops infinitos no `eval`: script persistente é `live_reload` com label
  estável; teste é `eval` curto ou `start_job`/`await_job`.
- Ações do jogo passam pelo servidor: usar os remotes certos
  (`ReplicatedStorage.Events.Remotes`) e os módulos de config
  (`ReplicatedStorage.Modules`), nunca escrever valor local achando que vale.
- Movimento/teleporte automático: receita provada (root-to-root + Humanoid Physics +
  CanCollide=false reafirmado + soltura ao pausar/em erro) — ver
  `roblox:real-mcp` → `references/character-automation.md`.
- Estado persistente entre reloads: `getgenv().__frutuosoBlade = getgenv().__frutuosoBlade or {}`
  (e limpar no Unload).
- Testar com o personagem real no jogo de verdade; avaliar ouro/XP/kills por número
  (antes/depois), não por "parece que está funcionando".

## 3. Estrutura de arquivos

```
FrutuosoHUB/
  Loader.lua          -- tela de key + intro (v0.1)
  Dispatcher.lua      -- escolhe o script do jogo pelo PlaceId
  Library.lua         -- UI Library (build de obsidian build_noliar.py)
  Example.lua         -- demo da Library (não é jogo real)
  games/
    blade_odyssey.lua -- script do BLADE ODYSSEY (PlaceId 136167497667219)
  tools/
    sync_real.sh      -- copia repo → workspace do Real
    dump_ui.lua       -- dump da UI de referência
  docs/
    WORKFLOW.md       -- este arquivo
    superpowers/specs/2026-12-20-key-system-design.md
```

## 4. Checklist de "pronto"

- [ ] `loadstring` compila sem erro (`check_script` limpo).
- [ ] `live_reload` sem erro de startup; console sem erros novos.
- [ ] Teste headless provou a funcionalidade (números reais).
- [ ] Teste visual/medidas quando mexeu em UI.
- [ ] Regressão do Loader/Dispatcher/Library ok.
- [ ] `docs` (spec/README) atualizado e commit com push.
- [ ] Jogo sem lixo: ScreenGuis de teste destruídos, script em estado limpo.
