# Frutuoso HUB — Guia de desenvolvimento de scripts de jogo

Tudo que foi aprendido criando e mantendo o `games/blade_odyssey.lua` (e os scripts
Loader/Dispatcher): arquitetura, padrões, APIs do jogo, armadilhas e checklist de teste.

> Arquivo irmão: [`LIBRARY_GUIDE.md`](LIBRARY_GUIDE.md) — API completa da Library.

---

## 1. Estrutura do repo e papel de cada arquivo

| Arquivo | Papel |
|---|---|
| `Loader.lua` | Tela de login/key (valida a key no servidor, `/api/key/validate`), intro, abre o Dispatcher |
| `Dispatcher.lua` | Lê o `PlaceId`, baixa e executa o script em `games/`, ou mostra "Script temporarily unavailable" |
| `Library.lua` | UI Library (gerada — nunca editar à mão; ver `docs/LIBRARY_GUIDE.md`) |
| `Example.lua` | Script de exemplo completo (Home, Automation, Quests, Shop, Teleport, Crafting, Settings, Discord) |
| `games/<jogo>.lua` | Script do jogo (ex.: `blade_odyssey.lua`), carregado pelo Dispatcher |
| `docs/` | Guias e notas de desenvolvimento (as specs de design ficam no repositório privado) |
| `tools/sync_real.sh` | Copia Loader/Dispatcher/Library/Example e `games/*.lua` para o workspace do executor (`${REAL_WORKSPACE:-$HOME/AppData/Local/Real/workspace}/FrutuosoHUB/`) |

Fluxo: **editar no repo → `bash tools/sync_real.sh` → compile check (`loadstring`) →
`live_reload` → testar headless (`FrutuosoBladeControl`) → commit/push + spec**.

## 2. Regras do projeto (contrato com o dono)

- Textos da UI **em inglês**, **curtos** (só o necessário: "Auto Fish", "Refresh"...).
- **Uma informação por linha** — listas viram uma label por item (`ui.relicStockLines`,
  `ui.bountyOfferLines`, `SetVisible(false)` nas vazias).
- Não mexer na lógica da key/Loader; não adicionar links do GitHub na UI do Loader.
- Script de jogo: nunca recarregar a Library — usar `getgenv().FrutuosoGetLibrary()`.
- Script de jogo: nunca inventar remotes/pastas/módulos; tudo vem de
  `ReplicatedStorage.Events.Remotes`, `ReplicatedStorage.Modules`, `workspace`.
- Preservar o controle headless e o padrão `S.*` de estado (tabela global do script).
- Toda ação de jogo dentro de `pcall`; nunca confiar em escrita local (gold/XP/drops
  são do servidor).

## 3. Anatomia do `games/blade_odyssey.lua`

```
[1] Carrega Library (getgenv().FrutuosoGetLibrary) e limpa instância anterior (getgenv().__frutuosoBlade)
[2] Serviços: RS, Remotes = RS.Events.Remotes, Modules = RS.Modules, P = LocalPlayer
    Hold = require(Modules.HoldAttack)  (setAuto/isAuto → M1)
    inv(remote, ...) -> ok, res   |   fire(remote, ...) -> ok   (sempre pcall)
[4] Constantes de farm: MAX_RISE = 8, GROUND_RAY (RaycastParams único), groundYAt()
[5] Funções de corpo: body() -> character, humanoid, root; releaseMotion(); placeCharacter();
    simpleTeleport(pos, lookAt); ensureTool(h)
[6] S = { ... } estado completo (running, selected, farm, weapon, bounty, trait, race,
    relic, fish, quests, esp, tracker, connections, diagLog, status, reason ...)
[7] Catálogo: buildCatalog() lê BountyConfig.BOUNTIES + MobTemplates + BASE_BOSSES +
    workspace.Mobs/ClientMobs → MOBS, BOSSES, ROWS, HINTS, MOB_NAMES/BOSS_NAMES
[8] Farm: findAnyModel, isTargetDead, findAliveTarget, hopTick (spawners), travelTick (portais),
    resetFarmProgress, selectTarget/toggleTarget/priorityList, farmStep + Heartbeat de posicionamento
[9] Janela: CreateWindow + AddHomeTab + AddDiscordTab + abas (Farm, Bounties, Progress,
    Relics, Fishing, Teleport, Player, Config)
[10] Helpers de jogo: weaponSkills/buildWeaponList/equipWeapon/refreshWeapons/refreshSkills/setAutoM1,
     bountyAllowed/bountyTick/setBountyAuto, trait helpers + traitTick, raceTick,
     npcPartPos/islandOfNpc/portalNameFor/goToNpc, fishCount/fishTick, relicTick, espTick,
     refreshInfo/refreshAllLabels, trackerTick
[11] Controle headless: ScreenGui FrutuosoBladeState > BindableFunction FrutuosoBladeControl
     (Status/Catalog/Select/Start/Pause/Configure/Refresh/Unload/GoNpc)
[12] Anti-AFK (P.Idled + VirtualUser), inicialização (races, refreshs) e loops em task.spawn
```

### Padrão de estado `S`

- Campos planos + sub-tabelas por subsistema (`S.fish`, `S.trait`, `S.bounty`...), cada
  uma com `auto`, `next` (cooldown de tick em `os.clock()`), `message`.
- Flags de UI espelhada usam `silent = true` ao redor de `SetValue` para não re-disparar
  o Callback.
- `S.connections` guarda `RBXScriptConnection`; `unload()` desconecta tudo, solta o
  personagem (`releaseMotion`, `Hold.setAuto(false)`), limpa ESP, destrói a UI.

### Controle headless (contrato de teste)

```lua
local ctl = game.Players.LocalPlayer.PlayerGui.FrutuosoBladeState.FrutuosoBladeControl
ctl:Invoke("Status")                       -- tabela com todo o estado (running, selected, alvo, kills,
                                           -- gold, goldPerHour, weapon*, bounty*, trait*, race*,
                                           -- relic*, fish*, quests*, esp*, diagLog, badTargets ...)
ctl:Invoke("Catalog")                      -- { mobs, bosses, bounties }
ctl:Invoke("Select", "Bandit")             -- seleciona um alvo (limpa seleção anterior)
ctl:Invoke("Select", { targets = { "Bandit", "Bandit Chief" } })
ctl:Invoke("Start") / ctl:Invoke("Pause")
ctl:Invoke("Configure", { target = "Bandit", targets = { ... }, autoM1 = true, autoTravel = true,
    distance = 6, folderOrder = { "Mobs", "ClientMobs" }, weapon = "Void Hunter",
    skillsAuto = true, skills = { "Hoarfrost Rend" }, skillsDelay = 0.6,
    bountyAuto = true, bountyFarm = { "Bandit", ... }, traitAuto = true,
    raceTargets = { "Human", "Vampire" }, raceAuto = true, relicAuto = true,
    fishAuto = true, fishSell = true, fishLimit = 100, questsAuto = true,
    espMobs = false, espBosses = false, ... })
ctl:Invoke("Refresh")                      -- reconstrói catálogo, armas e relê dados de bounties/relics
ctl:Invoke("GoNpc", "Void Dealer")          -- teleporta (via portal se preciso) até o NPC
ctl:Invoke("Unload")
```

Regras: `Status` devolve tudo que o robô de teste precisa (flags + snapshots); comandos
nunca lançam erro (pcall dentro); `Configure` espelha no widget com `silent`.
`getgenv().__FrutuosoBladeControl` também aponta para o controle.

## 4. Utilidades do script de jogo

- `body()` → `character, humanoid, root` (HumanoidRootPart).
- `releaseMotion()` → restaura colisão/estado ao soltar (`CanCollide=true`, Running).
- `placeCharacter(root, dest, look)` → CFrame + Physics + CanCollide=false (teleporte de farm);
  reafirma `CanCollide=false` dos membros todo quadro (o jogo religa ao trocar de forma).
- `simpleTeleport(pos, lookAt)` → CFrame direto, zera velocidades, volta para Running
  (para NPC/altar/pier; não usar em queda livre sem chão).
- `ensureTool(h)` → garante a arma na mão: usa `CurrentWeapon`, senão `CurrentFruit`,
  senão `CurrentPower` (equipa do Backpack). Não desliga o Hold nesse caminho
  (desligar criava atraso de re-armar o M1 a cada troca de alvo).
- `groundYAt(x, z, fromY, character)` → raycast com `GROUND_RAY` (Exclude character,
  `Workspace.Mobs`, `Workspace.ClientMobs`) de `fromY+3` para baixo (500 studs).

## 5. Conhecimento do jogo: Blade Odyssey (PlaceId 136167497667219)

### 5.1 Mundo e catálogo

- Mobs ficam em `Workspace.Mobs` e `Workspace.ClientMobs`; chefes também aparecem em
  `Mobs` (até de outras ilhas, porque os modelos existem na árvore).
- `Workspace.Environment.<Ilha>` contém os modelos da ilha (mesmo quando não carregados
  os modelos aparecem sem BaseParts — streaming desliga as partes); `Workspace.Spawners.<Ilha>`
  tem as partes de spawn dos mobs; `Workspace.Portals.<Ilha>` (`Attribute "PortalName"`)
  para teleporte por ilha; `Workspace.Interactables` (Void Dealer, Trait Altar, Races,
  Merchants/...).
- Ilhas conhecidas: Mushroom Village, Floating Village, Red Valley, Skull Island,
  Sky Island, Snow Peaks, Shiganshina District, Shadow Realm, Ancient Tree, Neon Oasis,
  Rush Altar.
- Módulos úteis: `Modules.BountyConfig` (lista de bounties: Key, Mob, Level, Gold, Island),
  `Modules.TraitConfig` (TRAITS com Id/Name), `Modules.HoldAttack` (M1: setAuto/isAuto).
- `RequestRacesInfo` devolve 18 raças `{ Name = ... }`.

### 5.2 Farm (mobs/chefes)

- **Alvo fantasma**: `ClientMobs` são cópias client-side sempre "vivas" (HP nunca cai).
  `S.folderOrder = { "Mobs", "ClientMobs" }` — `findAliveTarget` varre nessa ordem.
- **Detecção de morte**: `isTargetDead(model, humanoid)` (Health<=0, state Dead,
  atributo/filho "Dead", Parent nil). Checado no Heartbeat e no farmStep.
- **Watchdog**: HP parado por 1,5 s com M1 ligado e à distância → `diagStuck()` (log
  `[Frutuoso Farm][diag] ...` + `S.diagLog`), blacklist `S.badTargets[model] = os.clock()+15`
  e solta o alvo em 3 s.
- **Sem alvo vivo**: `hopTick` pula entre os spawners (`Workspace.Spawners.<ilha>`) a cada
  0,55 s (marca presença p/ respawnar e fica no lugar certo quando nasce); depois
  "Waiting for respawn" limitado a 3 s; então `travelTick` (portais por `RequestTeleport`)
  se `S.autoTravel`.
- **Posicionamento**: alinha o **centro (root)** do jogador ao do mob (`tr.Position`),
  com piso real `groundYAt` (`y = max(mobY, ground + rootAboveGround + 0.5)`) e teto
  `MAX_RISE = 8` acima do piso (mobs gigantes) — resolver o bug de "entrar no chão".
  Modos de TP: Behind / In front / Above / Orbit (`S.farmType`), slider Distance e Height.
- **Multi-seleção com prioridade**: `S.selected` (dict) + `toggleTarget`; `priorityList()`
  ordena chefes primeiro (BOSS_NAMES) e nível decrescente; chefes morrem em <0,5 s e o
  loop cai para o próximo selecionado enquanto ele respawna.
- Slider "Altura" mínimo 0 (não descer abaixo do chão).

### 5.3 Armas e skills

- Armas possuídas = filhos de `ReplicatedStorage.Skills` presentes em `Player.Inventory`
  ou `Player.Backpack` (+ `Stats.CurrentWeapon/CurrentFruit/CurrentPower`).
- Skills da arma = filhos de `Player.AvailableSkills` com atributo `SkillLevel > 0` que
  existem em `RS.Skills[arma]`, ordenadas por nível (= Z, X, C, V).
- Cast: `Remotes.RequestSkillUse:FireServer(skillName, true)`.
- Cooldown: `Player.SkillsOnCooldown.<Skill>.Value` é **epoch `os.time()`** (expira quando
  `v > os.time()`); ausente = pronto. Auto Skills: 1 cast por tick (0,6 s), round-robin,
  só com a arma do `S.weapon.current` na mão.
- Equipar: se o Tool está no Backpack → `Humanoid:EquipTool`; senão
  `Remotes.Weapons.RequestEquipWeapon:FireServer(nome)` e tenta `EquipTool` após 1 s.
- Auto Attack (M1): `Hold.setAuto(true/false)`; único checkbox (Farm).

### 5.4 Bounties

- `Remotes.BountyRequest` (RemoteFunction): ações `Get`, `Accept(index)`,
  `Claim(questId)`, `Abandon`; `Accept` só funciona perto do quadro ("TooFar").
  Retorna `false` ou `true`/string.
- `Get` devolve `{ Active = { Key, Progress, Goal, Complete, QuestId, ExpiresAt }, Offers = { ... },
  OffersRefreshAt, Now, Completed }`.
- Dropdown "Bounties to farm" (marcado = farmar, default todos): com todos marcados
  pega a oferta de **maior gold** entre as permitidas; com seleção manual do farm só
  aceita ofertas de mobs selecionados; bounty ativo fora da lista é abandonado.
- Auto Bounties **nunca** troca o alvo escolhido pelo usuário; só assume o farm quando
  não há seleção (`S.bounty.autoSet` + snapshot `prevSel/prevTarget/prevRunning`);
  desligar restaura o estado anterior.

### 5.5 Traits (Trait Altar)

- `Remotes.TraitRequest`: `Get` → `{ Crystals, Gold, GoldCost = 2500, Equipped = { [slot] = nome },
  Items = { { Name, Type, Trait } }, Pity = { Legendary, Mythic } }`.
- **Reroll pelo NOME do item**: `InvokeServer("Reroll", itemName, keepIds)`. Enviar o
  número do slot retorna `(false, "NotEligible")`. Retorno: `(true, { Rolled = ..., Kept = bool })`
  ou `(false, "NoCrystals" | "NoGold" | "TooFar" | "Busy" | "NoData" | "NotOwned" | "NotEligible")`.
- Custo real: **1 Trait Crystal + 2500 gold**; exige estar **ao lado do Trait Altar**
  (Red Valley, ~`940, 12, -893`; o prompt fica fora da ilha até viajar).
- `keepIds` = filtro allow-list: roll fora da lista é descartado (trait atual mantido);
  lista vazia descarta tudo → quando o filtro está vazio mande **todos os ids**
  (`TraitConfig.TRAITS`).
- Dropdown do item = nomes de `Equipped` (Void Hunter, Ruination, Titan Fruit...).
- Roll: `traitTick` viaja para Red Valley se o altar não estiver carregado
  (`RequestTeleport "Red Valley"`), `simpleTeleport` a 5 studs, verifica Keep/cristal/ouro,
  rerolla; para ao faltar recurso.

### 5.6 Races

- Dropdown multi "Target Races" (`S.race.targets` + `S.race.list` das 18 raças de
  `RequestRacesInfo`): `raceTick` para quando a raça atual está em `targets`
  (`reached: X`). Roll = `Remotes.RollRandomRace:InvokeServer()` (1 Essence of Rebirth);
  troca direta = `Remotes.RequestRaceChange` (preço do jogo).

### 5.7 Relics (Void Dealer) e Quests

- `Remotes.VoidDealerRequest`: `Get` → `{ Traces, Rotation, Stock = { { Item, Price, Bought } },
  Relics = { { Item, Progress, Need/Ready } } }`; ações `Buy`, `Open`, `Upgrade`.
  Dealer em Neon Oasis (~`1643, 24, 2282`); precisa estar perto ("TooFar").
  Stock exibido **uma relíquia por linha**.
- Golden quests: `Remotes.RequestGoldenQuests` / `RequestClaimGoldenQuest`;
  Battle Pass: `Remotes.RequestClaimBattlePass` (claim automático).

### 5.8 Fishing (Floating Village)

- Prompt: `Workspace.Environment["Floating Village"]["Fish Pond"]` (Part) >
  `ProximityPrompt` com `ActionText = "Fish"` (hold 2,5 s, range 45). A ilha só tem o
  `Fish Pond` quando está carregada.
- Ponto de pé (madeira do hangar/pier): `FISH_SPOT = Vector3.new(245, 20.3, 1648.4)`
  (referência do dono; prompt a ~26 studs).
- **Insta E**: `fireproximityprompt(prompt)` em loop (~0,12 s) sem hold → ~3 peixes/s.
- Peixes viram itens do `Player.Inventory` (Bird Fish, Mediocre Mackerel, Carpe Diem,
  Alien Fish...). "Fish Bones" é material (não vender); "Sir Swims-a-Lot" não é vendido.
- Venda: `Remotes.Merchant.SellAllFish:FireServer()` — RemoteEvent, **só funciona ao
  lado do Fisherman** (`Interactables.Merchants.Fisherman`, ~`311, 21, 1728`, mesma ilha).
  Testado: 59 peixes → 0, +5.388 gold.
- Loop do Auto Fish: sem prompt → travel Floating Village; fora do `FISH_SPOT` →
  `simpleTeleport`; senão dispara prompt. Sacola >= limite → teleporta pro Fisherman,
  `SellAllFish` a cada 0,6 s, conclui quando sacola zera ou para de cair por ~1,6 s
  (peixe atrasado do último E fica "1 left"), soma em `sold` e volta pro `FISH_SPOT`.
  Ao ligar Auto Fish o Auto Farm é pausado (evita disputa de teleporte).

### 5.9 Teleport (ilhas, NPCs)

- `Remotes.RequestTeleport:FireServer("<Island>")` (nome da pasta do portal) teleporta
  na hora. Pode falhar/seco se disparado em rajada — espere ~1 s entre tentativas e
  confira a posição.
- `Go to NPC`: acha o NPC em `Workspace.Interactables` (+ `Merchants`), ou descobre a
  ilha (`Workspace.Environment.<Ilha>` contendo modelo com o nome; fallback
  Trait Altar/Blacksmith → Red Valley, Void Dealer/Void Artisan → Neon Oasis), viaja
  pelo portal, espera o BasePart carregar (até 12 s) e teleporta a 5 studs. Ilha
  desconhecida → testa cada portal por 2,5 s.
- Nunca dê CFrame num ponto sem chão carregado: o personagem cai no void e respawna.

### 5.10 ESP e utilidades

- ESP via `Drawing` (Text no topo de mobs/chefes, cor laranja p/ chefes); Anti-AFK via
  `P.Idled` + `VirtualUser:CaptureController()/ClickButton2`; tracker de gold/hora;
  sessão em minutos; Config com Interface/Theming/Themes/SaveManager.

## 6. Padrões de UI aplicados no jogo

- Aba `Config` = bloco completo do `Example.lua` (Interface, Theming, Themes,
  Configuration/autoload) + `Window:AddDiscordTab(...)` para o botão Discord funcionar.
- Botões/toggles com textos curtos; resultados em labels separadas; `SetVisible` para
  linhas dinâmicas (listas) e mensagens opcionais.
- Todo elemento espelhado por `Configure` usa `silent` para não re-disparar `Callback`.
- Ações de botão que mexem com o personagem rodam em `task.spawn` + pcall (não travam
  a UI).

## 7. Armadilhas e erros já vistos (não repetir)

| Problema | Causa / correção |
|---|---|
| Farm colado em cadáver / "Waiting for respawn" eterno | alvo fantasma em `ClientMobs` e Health atrasado → prioridade de pasta + `isTargetDead` + blacklist + espera de 3 s |
| Personagem afunda no chão com mobs grandes | alinhar pés-a-pés dá correção negativa → centro-a-centro com piso real + `MAX_RISE` |
| M1 para de sair na troca de alvo | não chamar `Hold.setAuto(false)` no `ensureTool` |
| `Reroll` de trait sempre `NotEligible` | argumento é o **nome** do item, não o slot |
| Trait rolava sem cristal | custo é crystal **E** gold; validar os dois |
| Roll de trait sempre descartado | filtro vazio descarta tudo → mandar todos os ids |
| Auto Bounties farma mob não escolhido / continua após desligar | não sobrescrever `S.selected`; snapshot + restauração ao desligar |
| Botão Discord não faz nada | falta `Window:AddDiscordTab` |
| Config só com "Menu" | faltam ThemeManager/SaveManager/Interface (bloco do `Example.lua`) |
| `require(Modules.Items)` pendurou a thread | evitar require de módulos enormes/que esperam; ler `Inventory` direto |
| Dropdown multi default só marca 1 | `SetValue` com dict completo após criar |
| `SetValue`/`SetValues` re-dispara efeito | flag `silent` no estado antes de espelhar |
| GitHub raw serve versão antiga | CDN cacheia por ~5 min; usar `?t=os.time()` / `raw.../refs/heads/main/` ou jsdelivr; conferir com `HttpGet(url .. '?x=' .. os.Random)` |
| `live_reload` mostra erro de `Color` transitório | teardown da instância antiga; confirmar pela janela nova + `Status` |
| Dois painéis / dois loops | nunca `execute` um script já rodando; usar `live_reload` |
| Testes "malucos" (toggle flipando sozinho) | o dono pode estar clicando no cliente durante o teste — checar `UserInputService.InputBegan` (`gp=true`) antes de culpar o script |
| Screenshot não mostra estado do switch | o toggle do Frutuoso é quadrado claro (ON) / escuro (OFF); confirmar por `BackgroundColor3` ou estado real |
| `loadstring` de arquivo com `\n` errado em patch | cuidado ao gerar Lua com scripts Python (usar raw strings p/ `\n` literal) |

## 8. Checklist de teste antes do commit

1. `bash tools/sync_real.sh` e compile check:
   `loadstring(readfile("FrutuosoHUB/games/blade_odyssey.lua"), "=BladeOdyssey")`.
2. `mcp__real__live_reload { filePath: ".../games/blade_odyssey.lua", label: "BladeOdyssey" }`
   → esperar `[Frutuoso HUB] Blade Odyssey loaded`.
3. `Status` inicial (catalogue, campos novos), `Configure` do que mudou, `Start`/`Pause`.
4. Medições reais: alvo(s), kills, gold, tempo, posições (`rootPos`, `lastDest`,
   `lastGroundY`), contadores (`fishFired`, `fishBag`, `weaponCasts`, `traitData`...).
5. Checar `gethui().FrutuosoHUB` para textos/labels novos e `vision_analyze` num
   screenshot (`PrintWindow` via ctypes) quando mexer em layout.
6. `mcp__real__get_console_output { severity: "errors", since: ... }` sem erros novos.
7. Atualizar a spec de design (no repositório privado, "Ajustes N"), skill
   `roblox:frutuoso-game-script-dev` (se aprendeu algo novo) e, quando for achado do
   jogo, `mcp__real__remember_game`.
8. Commit + push (`git -c user.name=... commit`, `GIT_TERMINAL_PROMPT=0 git push`).

## 9. Ferramentas do executor (MCP) mais usadas

`eval` / `execute_file` (Luau no cliente), `live_reload` (recarrega script em loop),
`script_grep` + `build_script_index` / `get_script_content` / `search_scripts` (código do
jogo), `fire_remote` / `call_method` / `get_instance_properties` / `search_instances`
(instâncias e remotes), `get_console_output`, `screenshot_window` (ou PrintWindow via
python), `remember_game` / `recall_game_memory` (memória do jogo entre sessões).
