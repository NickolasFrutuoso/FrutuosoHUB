# Anime Pixel Legends — notas do script (place 127888232241302)

Frutuoso HUB — `games/anime_pixel_legends.lua` (v0.1), Dispatcher `["127888232241302"]`.

## O jogo (v917)

- Creator: FairsGames. Jogo de "roll & battle" com unidades (gacha por gemas) que lutam na
  Historia (65 fases, 13 capitulos, 4 dificuldades: NORMAL / HARD / NIGHTMARE / ABYSS).
- Remotes em `ReplicatedStorage.Remotes`: 25 RemoteEvents + 48 RemoteFunctions.
  Os que o script usa: `Story`, `Setting`, `Battle`, `Roll`, `Claim`, `Code`.
- Dados do jogador: `require(ReplicatedStorage.Client.PlayerData).Get()` (tambem `Client.State.Peek()`):
  `gems`, `level`, `xp`, `story` (estrelas por fase, 1..65), `storyHard`, `storyNight`,
  `storyAbyss`, `storyAuto`, `auto`, `speed`, `pity`, `owned`, `rolls`, `best`.
  Obs.: `d.best` nao E indice de fase liberada; para a proxima fase use `Story.Next(stars)`.

## APIs confirmadas ao vivo

| Acao | Chamada | Retorno |
|---|---|---|
| Iniciar fase | `Story:InvokeServer("start", fase, diff)` | `{ok=true}` ou `{ok=false, msg="BEAT 1-3 ON NORMAL TO OPEN 1-4"}` |
| Sair da luta | `Story:InvokeServer("leave")` | |
| Auto historia do jogo | `Setting:FireServer("storyAuto", true\|"repeat"\|false)` | `storyAuto = true` = mapa apos mapa ate perder; `"repeat"` = repete a fase |
| Velocidade da luta | `Setting:FireServer("speed", n)` | `n <= Defs.MaxSpeed(d)` (medido: 2; `speed=3` vira 2) |
| Auto summon do jogo | `Setting:FireServer("auto", bool)` | campo `auto` |
| Auto raid | `Setting:FireServer("raidAuto", bool)` | campo `raidAuto` |
| Roll | `Roll:InvokeServer(qtd, nil, nil, nil, nil)` | `{ok=true, results={{key, stars, evo, new, dupe},...}}` |
| Roll (recusa) | — | `{ok=false, msg="Summoning too fast - wait a second"}` |
| Daily | `Claim:InvokeServer("daily")` | `{ok=true, reward={...}}` / `{ok=false,msg="..."}` |
| Offline | `Claim:InvokeServer("offline")` | `{ok=true}` / `{ok=false,msg="Nothing to collect"}` |
| Milestone | `Claim:InvokeServer("milestone", id)` | (ids do Index; nao usado na v0.1) |
| Code | `Code:InvokeServer(codigo)` | `{ok=false,msg="That code doesn't exist"}` quando invalido |

- Battle (RemoteEvent OnClientEvent): `state`, `wave`, `attack`, `hit`, `st`, `bstats`, `die`, `cxp`,
  `xp`, `cleared`, `heal`, `special`, `mend`, `bond`, `miss`, `proc`, `stats`, `drop`, `crestToken`,
  `ingr`, `chatmsg` e no fim `storyend` = `{win, stage, diff, gems, stars, drops, gear, frags, ore, ...}`.
- Custo do roll: `Defs.RollCost = 100` (1x) e `Defs.Roll10Cost = 1000` (10x — sem desconto).
  Cooldown medido: ~1,4 s entre rolls aceitos (recusa "Summoning too fast - wait a second").
- Raridades (`Defs.Rarities`): Rare 3★ 79,98% · Epic 4★ 15% · Legendary 5★ 5% · Mythic 6★ 0,02%.
  `Defs.RarityOf(key)` devolve a tabela da raridade (`name`, `stars`); `Defs.Def(key)` o def da
  unidade (`name`, `rarity` 1..4, `class`, `hp`, `atk`).
- Fases: `Story.Count = 65`, `Story.Next(stars)` = primeira fase liberada com 0 estrelas,
  `Story.DiffUnlocked(d, diff)`, `Story.Diffs[1..4].name`. A estrela por fase fica em
  `d.story` (normal) / `storyHard` / `storyNight` / `storyAbyss` (chaves numericas 1..65).
- A luta roda em tempo real no servidor (com `speed=2`, fase 1 levou ~25 s; fase 4-5 ~30-40 s).
  Vitoria: `story[stage]` sobe para 3 estrelas e `storyend.win = true`.
- Sem anti-cheat de teleporte/remotes conhecido. O servidor valida tudo (gems/level nao mudam
  por conta propria). O script so chama os remotes oficiais.

## Estrutura do script v0.1

- Abas: Farm (Auto Story) · Summon (Auto Roll) · Rewards (daily/offline/codes) · Player · Config.
- Controle headless: ScreenGui `FrutuosoAnimePixelState` > BindableFunction
  `FrutuosoAnimePixelControl` (`getgenv().__FrutuosoAnimePixelControl`),
  comandos `Status`, `Configure`, `Start`, `Stop`, `Fire`, `Unload`.
- Arquivos salvos: `FrutuosoAnimePixel/prefs.json` (no workspace do executor).
- Farm: modos `Next` (Story.Next), `Repeat` (slider Stage 1..65), `Highest` (maior fase com
  estrela). `storyAuto` e ligado em `true` (Next) ou `"repeat"` (Repeat/Highest) e a fase e
  iniciada por `Story:InvokeServer("start", fase, diff)`; o hook de `Battle` marca `inBattle`
  e conta vitorias/derrotas em `storyend`. "Lower Diff on Lose": 2 derrotas seguidas descem a
  dificuldade. "Max Battle Speed" aplica `Setting:FireServer("speed", Defs.MaxSpeed(d))`.
- Summon: auto roll com reserva minima (`Keep Gems`), `1x`/`10x`, `Stop on Mythic` (desliga o
  auto roll ao sair Mythic). Conta pulls por raridade, melhor pull e gemas gastas.
- Rewards: daily a cada 30 min, offline a cada 2 min, campo de code + botao Redeem.
- Player: Anti AFK (VirtualUser ClickButton1 a cada 90 s).
- Config: Save prefs, Reload UI (readfile), Unload, Rejoin, Copy Script URL.

## Notas de teste (22/12/2026)

- Boot: 0 erros; speed=2 aplicado; storyAuto=true; `start(4, NORMAL)` aceito; WIN fase 4
  (+290 gemas) e fase 5 (+550) encadeadas automaticamente; depois fase 7 (+395).
- Auto roll 10x: 8200 gemas gastas em 8 rolls de 10 quando ligado na UI (reserva 1000 -> para
  quando gemas < 1000 + custo); `Stop on Mythic` ainda nao disparou (0,02% por pull).
- 10x retorna 10 resultados; `stars` do resultado vem 0, a raridade real sai de
  `Defs.RarityOf(key)` (ex.: bamboo = Rare, reaper = Epic).
- `d.story` usa chaves numericas: `Story.Next(d.story)` = 1 enquanto 1..3 tem 3★; passar `d`
  inteiro devolve 1 sempre (foi por isso que `Next(d, 1)` parecia errado).

## v0.2 — Auto Claim de tudo + Free Pull + Auto Hatch

Pontos de coleta pesquisados (todos por remote oficial):

- `Claim:InvokeServer("all")` — conquistas em bloco; devolve `reward = {count, gems, ore, eggs, gear}`.
  Ex.: `count=2, gems=2000, eggs=1`. Quando nao ha nada: `{ok=false, msg="Nothing to claim yet"}`.
- `Claim:InvokeServer("milestone", id)` — IndexRewards (`Meta.IndexRewards`: own8, own16, own32, own48,
  own64, own80; progresso = nº de lutadores) e Achievements (`Meta.Achievements`, 55 metas: w10..w100,
  evo1..evo80, story5..stars135, raid1 ...). O flag de resgatado fica em `d.ms[id]`.
  `Meta.MilestoneProgress(d, entrada)` devolve o progresso atual; `Meta.Claimable(d)` devolve
  `{milestones, daily, index, missions}` (booleans) — o "all" NAO pega os IndexRewards, por isso o script
  resgata os dois.
- `Claim:InvokeServer("mission", id)` — missoes diarias (`Meta.Missions`: waves, kills, specials, bosses, rolls;
  progresso em `d.quest.prog[stat]`, resgatado em `d.quest.done[id]`). `Claim("bonus")` quando todas feitas
  (`d.quest.bonus`).
- `Claim:InvokeServer("daily")` — login streak (`d.daily = {streak, day, claimed}`).
- `Claim:InvokeServer("offline")` — `Nothing to collect` quando vazio.
- `Claim:InvokeServer("group")` — grupo do jogo (`Defs.Group = 52278791`); recusa `Join the group first`
  se `Player:IsInGroup(52278791)` for false (so tenta quando estiver no grupo).
- `Roll:InvokeServer(10, nil, "free", nil, nil)` — 10 pulls gratis por dia (`Defs.FreeEvery = 86400`,
  `FreePulls = 10`); recusa `Your next free summon is in 24h`. `d.freeAt` no cliente fica defasado,
  entao o script tenta e usa a mensagem para o cooldown.
- `Pet:InvokeServer("hatch", n)` — choca ovos comuns (`Pets.Eggs(d, "egg")`); `n` limitado por
  `Pets.HatchMany` e `Pets.Room(d)`; variantes `"beast"` (ovos de boss rush) e `PixelmasCrystal`
  (ovos de inverno). Sem ovos: `{ok=false, msg="No pet eggs - they drop in Inf", noEggs=true}`.

Implementado na v0.2 (aba Rewards): toggles **Auto Claim All**, **Auto Free Pull**, **Auto Hatch Pets**
(alem de Auto Daily/Auto Offline), botoes Claim All / Free Pull / Hatch e linhas de status
(Last Claim, Ready Now = milestones+missions+bonus prontos, Free Pull, Hatch). `RX.claimTick(force)` roda
a cada 8 s com Auto Claim; `RX.freeTick` tenta o 10x gratis e se recusar guarda 30 min;
`RX.hatchTick` choca ovos quando ha espaco.

Nao automatizado ainda (fica para v0.3 se precisar): Tavern (jogo diario de comida, `d.tav`),
Pixelmas (evento de calendario, `PixelmasClaim(id, ...)`), Arena (`arenaTickets`), BossRush (`Rush`),
WorldBoss (`gbossFights`), Raid/Dungeon, salvage de gear (`Gear("autokeep"|"salvage")`), reforge/craft.
