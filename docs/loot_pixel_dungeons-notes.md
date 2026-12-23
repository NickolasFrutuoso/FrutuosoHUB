# Loot Pixel Dungeons! (place 122896380254082, v850, Tiny Tavern)

Jogo 2D pixel-art jogado inteiro na UI: `workspace` só tem Terrain, `Character == nil`.
Tudo é atributo + remote. Script do HUB: `games/loot_pixel_dungeons.lua` (v1.0).

## Onde mora o estado

- `ReplicatedStorage.PixelDungeon` (ModuleScripts): `Shared, DungeonList, ClassData, CombatData,
  ItemData, PetData, ShopData, CampfireData, VaultData, IndexData, MomentumData, SettingsData,
  HubData, HardcoreData, StormData, RaceData, GiftData, TitleData, QoL, InputKit, KeybindData`.
  Pastas: `Runs/`, `Entities/`, `Remotes/`, `PetRemotes/`, `ShopRemotes/`, `IndexRemotes/`,
  `CharacterRemotes/`.
- `Shared`: `DUNGEON_ORDER, DUNGEONS, DIFFICULTY_ORDER, ABILITIES` (fireball range 13 cd 2.5,
  glacier_bloom, frost_nova...), `ABILITY_KEYS = {"Q","E","R","F"}`, `PLAYER` (speed 8.2, dashSpeed 26,
  dashRecharge 1.1, hubSpeed), `resolveMove(x, z, dx, dz)`, `screenDirToWorld(sx, sy)`,
  `cooldownKeys(player, ability) -> "CD_<ability>"`, `floor` (layout da run atual).
- `LocalPlayer`: `Zone, X, Z, FX, FZ, Anim, HP, MaxHP, Level, XP, XPNext, Gold, Power, SpellPower,
  AttackType, AttackSpeedMult, PetAttackSpeedMult, Slots` (JSON `{"Q":"fireball","E":"glacier_bloom"}`),
  `Abilities`, `Inventory`, `Gear`, `StatPoints, HP, DashCharges, DashMax, Party (JSON), PartyLeader,
  PartyId, CD_<ability>/CDMax_<ability>` (timestamps em `workspace:GetServerTimeNow()`), `RunId`.
- `PixelDungeon`: `Dungeon, Difficulty, InLobby, RoomId, RoomIndex, RoomCount, Wave, WaveCount,
  DoorOpen, Leader, Cleared, RunBusy, BossDefeated, FloorSig, FloorSeed, `PartyMeter/Max`.
- `Runs.R####` (uma por run no servidor): `Leader, Dungeon, Difficulty, RoomId, RoomIndex, RoomCount,
  Wave, WaveCount, Cleared (lista de salas limpas), DoorOpen, Hardcore, BossDefeated, FloorSig`.
- `Entities/E####`: `Kind, X, Z, HP, MaxHP, Run, Elite, Stunned, Chill, Windup` — filtrar por `Run`.

## Layout da dungeon (`Shared.floor`, montado pelo cliente)

- `floor.rooms[i] = {index, id, cx, cz, x0, x1, z0, z1, kind ("fight"/"treasury"...), main, room}`.
- `floor.bridges = { {south = 1, north = 2, rect = {x0, x1, z0, z1}}, ... }` — cada bridge é a porta
  entre a sala `south` e a `north` (a porta fica entre z0/z1 da bridge).
- `floor.mainCount`, `floor.boss`, `floor.start`, `floor.shape` ("climb"), `floor.dungeon`.
- Andar: a sala 1 fica no topo (z maior) e as seguintes descem (z menor). A saída é SEMPRE a
  bridge `south == RoomIndex` (next room = north). Na última sala (boss) não há próxima: depois de
  `BossDefeated` o caminho é andar para o fundo (`z0` da sala) — o run termina sozinho e volta pro hub.

## Movimento — métodos medidos (2026-12-22)

| método | velocidade | observação |
|---|---|---|
| `Move:FireServer(x,z,...)` | ~1.3 u/s | cliente reenvia a posição dele por cima |
| `MoveU:FireServer(x,z,...)` | ~2.4 u/s | idem, é o remote "rápido" do cliente |
| Move + MoveU juntos | ~1.8 u/s | — |
| `keypress(87)` (Real) | 0 | não dispara `UserInputService.InputBegan`; `keydown` é nil no executor |
| **`IK.touchMove = Vector2.new(sx, sy)`** | **8.2 u/s (cheio)** | caminho oficial (joystick touch) |
| `IK._press("dash", "touch")` | burst ~26 u/s | 2 cargas, recarga 1.1 s; usa a direção do touchMove |
| jump no estado do cliente (u9451) | ~12 u no 1º, depois 1.3 | servidor limita; não passa do teto de 8.2 |

O cliente lê o eixo de movimento em `InputKit.move()` (DungeonClient ~L17900): se
`touchMove.Magnitude > 0.05` ele usa `touchMove.X, touchMove.Y`; senão lê o teclado (`u9523[W/A/S/D]`)
e, por fim, o gamepad. Com `IK.touchMove` aceso o loop do próprio cliente faz a predição, colide com
`Shared.resolveMove` e manda `MoveU` a 20 Hz — daí a velocidade cheia.

- `screenDirToWorld`: `(0,-1) -> (-0.71,-0.71)`, `(0,1) -> (0.71,0.71)`, `(-1,0) -> (-0.71,0.71)`,
  `(1,0) -> (0.71,-0.71)` (isométrico 45°). Inversa usada no script: `sx = wx - wz`, `sy = wx + wz`.
- Parar: `IK.touchMove = Vector2.zero` (o script faz isso em "attacking", lobby, idle e no Unload).
- `IK._press("dash", "touch")` dispara o `tryDash` do cliente (a direção vem do touchMove atual);
  `IK._press("Q", "touch")` dispararia `tryAbility("Q")` mas a mira em modo kbm é a do mouse.
- `IK._press` só chama listeners registrados com `{sources = {pad/touch}}` — precisa passar "touch".
- `IK.hudFocus` / `IK.exclusive()` (painel de configurações aberto) zeram o movimento.
- `MenuOpen` (Esc) aberto = cliente não anda; `keytap escape` via input nativo fecha.

## Habilidades — formato real do `Ability:FireServer`

`Ability:FireServer(slotKey, aimDX, aimDZ, playerX, playerZ)`:

- 1º arg é a TECLA do slot ("Q"/"E"/"R"/"F"), não o nome da habilidade (o servidor faz
  `Slots[arg1]`).
- 2º/3º são o alvo RELATIVO ao jogador (`aimX - x`, `aimZ - z`), 4º/5º a posição do jogador.
- Range/cooldown em `Shared.ABILITIES[nome]` (fireball range 13, cd 2.5, windup 0.15, mult 1.7).
- Cooldown lido de `Player:GetAttribute(Shared.cooldownKeys(P, nome))` (= `CD_<nome>`) contra
  `workspace:GetServerTimeNow()`.
- `Attack:FireServer(fx, fz, x, z)` — facing unitário + posição (cooldown =
  `ItemData.ATTACKS[AttackType].cooldown / (AttackSpeedMult * PetAttackSpeedMult)`).

Teste ao vivo: `Ability:FireServer("Q", 0, -3, x, z)` com `CD_fireball` expirado → `CD_fireball`
virava +1.97 s e `Anim` = "attack" (o cast passou). Com o nome ("fireball") no 1º arg o servidor
ignora e o CD não muda.

## Fluxo de entrar na run (o script faz)

1. `Hub:InvokeServer("partyCreate", {minLevel = 1, dungeon, difficulty, public = false})` (ou
   `partySet` se já for líder) → `partyStart`.
2. `Zone == "run"` e `InLobby == true` → `Run:FireServer("start", difficulty)` (só o líder).
3. Rooms: lutar até `Entities` (da run) zerar → andar para o centro da próxima sala (`floor`);
   `treasury` não tem inimigos → segue direto.
4. Última sala (boss): depois de `BossDefeated` (entities 0), andar para o fundo (`z - 8`) → run
   termina, volta para o hub e o ciclo reinicia.

## Outras ações verificadas

- `CharacterRemotes.ClaimDaily:InvokeServer()` → `{ok=false, err="Already claimed today"}` quando já
  pegou (o script mostra em Rewards).
- `QoL.inventory()/bestPlan(inv, level)` → `Inventory:FireServer("equip", itemId, slot)` para o
  auto-equip.
- `SpendStat:FireServer(statIdx, pontos)` → gasta `StatPoints` (o script põe tudo em SpellPower).
- `Combat:FireServer("finisher")` quando `PartyMeter >= PartyMeterMax`.
- `Remotes.Run/Hub` para o loop de party; `QoL:FireServer("afk")` = campfire AFK.

## Pitfalls

- `MoveU` sozinho não anda rápido: o cliente reenvia a posição dele (predita) a 20 Hz por cima.
- `Ability` com nome em vez de tecla = recusa silenciosa.
- `Shared.floor` só existe dentro da run (no hub é nil / outro floor).
- `DoorOpen` no attr é verdadeiro com a sala limpa, mas a porta é um vão na parede: é preciso mirar
  no centro da próxima sala, não "andar para baixo".
- `IK._press("dash")` sem source não dispara nada (listeners filtram `sources.touch`).
- `getgc(true)` trava o cliente no Real — usar `filtergc("table", {Keys = {...}}, true)`.

## v1.1 — dodge, kite, loot, boons, traps, hardcore

### Loot (Fx "drop")
- `Remotes.Fx.OnClientEvent("drop", {id, kind, x, z, fromX, fromZ, rarity, base, ...})`;
  `"pickup"` com `{id}` remove. `kind`: `chest` (bau do boss), `item`, `tome`, `gold`, `heal`.
- Raio de coleta do cliente (`u917.PICK_REACH`): gold 3.4, chest 1.4, item 1.5, tome 1.5. Não há remote de
  pick: o servidor coleta sozinho quando a posição chega no raio.
- O bau do boss cai no ponto onde ele morreu (`x=0,z=-247` no golem_arena) e some no `pickup`; os itens
  (staff/spellweave...) e o gold (43 x6) caem em volta. O script guarda os drops e vai até cada um antes
  de avançar (fase "loot").
- Se o jogador já estiver em cima do ponto (ex.: passando pro "exit"), o pickup vem na hora.

### Cartas (boons — `Remotes.Momentum`)
- Server → cliente: `Momentum.OnClientEvent("boon", {offer, choices, seconds, moment})` com
  `moment` = "room" | "miniboss" | "vault"; `choices[i] = {id, name, text}`.
- Escolha: `Momentum:FireServer("boon", index, offer)` (index 1..3 em `choices`, `offer` é o número do
  evento). O servidor responde `"boonTaken"` e o picker do cliente fecha sozinho.
- Definições em `MomentumData.BOONS` (17): quick (cd), keen (crit), thunderclap (crit shock), frost,
  purse (gold), magnet, rally (kill heal), fleet, stone, vigor, mend, tailwind, wingbeat, rod, fireproof,
  snowstride, grounded. O script pontua por `id` (POWER > SPEED/LOOT > defesa) e pega a melhor.

### Armadilhas (kind "traps")
- `room.room.spikes = {{X, Y}, ...}` relativo ao centro da sala (`Shared.floor.rooms[i].cx/cz`);
  mundo = (cx + X, cz + Y). No `spike_run` são duas colunas (±4.17) em 8 linhas de z.
- O server manda `Fx("spike", {x, z})` a cada disparo (~0.8 s, ciclo de ~6.5 s): é o aviso de onde o
  espinho subiu. O script desvia com repulsão (raio 3.2) ao andar nas salas de armadilha.

### Dodge / distância
- `Shared.ENEMIES[kind]`: `attackRange, windup, damage, cooldown, recover, ai, keepAway, arrowSpeed,
  hitRange, lungeRange, boss, minion, ...`. Summoners: tomb_caller→sand_skitter, rime_caller→ice_wisp,
  squall_caller→storm_kite, cinder_caller→ember_imp (ai="summoner", summonCount 2, maxMinions 4).
- Bosses: golem (attackRange 3, waveRange 18, waveTell 1.3, waveEvery 8, boulder 14), frost_lich
  (attackRange 9, ring), forge_titan (3.6), scorpion (lungeRange 7), ignaros (flight/slam/pounce...).
- Telelétricos: atributos do inimigo `Windup=true` / `Anim="windup"` (tempo = `def.windup`); o cliente
  desenha o aviso. `Fx("warn", {x, z, r, t})` = área no chão que vai estourar (usado pelas skills do boss).
  `Fx("safeZone", ...)` também existe.
- Script: `RX.danger` lê warns + windups (dá um dodge por windup, janela dos últimos 0.45 s), sai
  perpendicular + para longe (`resolveMove` sonda o lado livre) e dá dash se tiver carga; fase "dodge".
- Kite: `kiteRange` (slider 0..10, default 5) → quando o alvo está mais perto que isso, anda para trás
  (fase "kiting") atirando; se a parede impede, desliza lateral; se ficar preso 1.2 s, para e atira.
- Prioridade de alvo: boss (-8), summoner (-5), minions (+3) sobre "mais perto".

### Hardcore
- `Hub:InvokeServer("partySet", {hardcore = true})` liga/desliga (o `Party` ganha `"hardcore":true`);
  `PixelDungeon.Hardcore == true` durante a run. `partyCreate` também aceita `hardcore`.
- Só vale antes de `partyStart` ("Already starting" depois); trocar dungeon/dificuldade no meio da run
  responde "Finish the current run first". `HardcoreData`: XP x1.5, luck x1.25, uma vida.
- Testado ao vivo: partySet {hardcore=true} → run medium hardcore vencida (6260 xp, 197 gold, 300/300 hp,
  30 dodges, 17 loots, 4 boons, ~200 s).

## v1.2 — auto sell + navigation grid

### Sell (= salvage)
- `Inventory:FireServer("salvage", itemId)` (o cliente manda só o id: `send("salvage", id)`).
  `Inventory` attr JSON: `{items:[{id, base, rarity, plus, ilvl, req, stats, src, cid}], ...}`.
- `QoL.inventory()` → `{items = {...}, equipped = {slot = itemId}}` (todos os itens, inclusive os
  equipados, aparecem em `items` → excluir o set de `equipped` antes de vender).
- Raridades: common < uncommon < rare < epic < legendary < mythical.
- Ordem do script: `equipBest()` (QoL.bestPlan) → se equipou algo, espera o próximo ciclo → vende
  os NÃO equipados com raridade <= `sellRarity` (dropdown Common/Uncommon/Rare/Epic/All), 0.22 s entre
  cada salvage. Testado: "Common" = nothing (itens comuns estavam equipados); "Uncommon" = vendeu os
  2 uncommons sobrando (grips+0, staff+0) e manteve os 7 equipados (inclusive rings/grimoire uncommons).

### Navegação (colisão)
- `RX.lineFree(x, z, tx, tz)` testa a linha reta com `Shared.resolveMove` amostrado.
- `RX.planPath(tx, tz)` = BFS em grade de 1.2 u pelos limites da sala (`floor.rooms[i].x0..x1/z0..z1`),
  célula vizinha só entra se `resolveMove` do centro atual chegar no centro dela (erro < 0.42 u).
  Custo medido: ~2–15 ms por plano (resolveMove 8.8 µs/chamada) → cache de 0.7 s.
- `moveToward` usa a linha reta quando livre; se bloqueada segue o waypoint (4 células à frente).
- Preso (posição não muda > 0.25 u em 0.6 s): gira 90° a direção e limpa o cache do path.
- Dodge: escolhe o lado com mais espaço livre testando 2 passos (2.4 u) em cada lado.

## v1.3 — sell multi + when full, shield mob (flank), drift/climb floors

### Auto sell
- Dropdown "Sell Rarity" virou MULTI (Common / Uncommon / Rare / Epic / All; `Multi = true`, valor = map `{Common=true,...}`).
  `RX.sellWanted(rarity)` compara o nome da raridade do item; "All" vende qualquer não-equipado.
- Toggle "Sell When Full": só roda quando `#inv.items >= BagSize` (attr do player; 36 no início, cresce com
  BagRows; teto `ItemData.MAX_BAG = 84`). Se o bag enche e nada casa com as raridades → vende qualquer sobra
  ("sold N (bag full)"). Continua equipando o melhor antes e nunca vende item equipado.

### Mob de escudo (Sandstone Shieldbearer)
- `CombatData.ENEMIES.sand_shieldbearer`: `ai="shield"`, `frontBlock=0.85` (85% do dano bloqueado de frente),
  `turn=2.2 rad/s`, `radius=0.6`, `hitRange=2.2`, `attackRange=1.9`, `speed=2.5`, `maxHealth=78`, `damage=9`.
- Aparece via `CombatData.SUBS.desert.soldier = {{"sand_shieldbearer", 0.16, 2}, {"scarab_charger", 0.16, 2}}`
  (substitui "soldier" nas ondas com 16% de chance, até 2 por onda).
- Facing do inimigo = atributos `FX`,`FZ` do folder em `PixelDungeon.Entities`.
- `combatTick`: se `bdef.frontBlock > 0` ou `bdef.ai == "shield"` → fase `flank`: orbita para
  `inimigo - facing * orb` (orb = clamp(dist, raio+1.5, raio+3.0)); quando `dot(player-enemy, facing) < 0`
  (atrás) → `backstab` (para e atira). Como 8.2 u/s >> 2.2 rad/s * orb, o bot fica atrás. Skills continuam.
  O kite (kiteRange) é ignorado nesse mob (senão ficaria de frente e levaria bloqueio).

### Piso "drift"/"climb" (mapas diferentes)
- Salas deslocadas em x e pontes em L: `bridge.segs` (v/h), `bridge.pads` (cantos), `bridge.rect` (bbox),
  `bridge.xs` (x da porta na sala), `floor.shape = "drift" | "climb"`, `floor.forks[i] = {from, rooms={a,b}, to}`.
- `RX.bridgePoints(b)` = pads (cantos) + ponta do último seg (`z0 - 1.2`), e o avanço segue
  `S.route` (índice `S.routeI`, avança quando chega a 1.8 u) até o centro da próxima sala.
- `RX.planPath`: grade 1.0 u (limite 110x110), bounds = sala atual + sala do alvo + pontes adjacentes
  (`rect`) + posição do player ±4; 4-vizinhos; célula vizinha válida se `Shared.resolveMove` chega nela
  (erro < 0.35*step).
- **Armadilha real do piso**: o servidor só aceita posições dentro da sala ativa; salas vizinhas na mesma
  linha (drift/climb) ficam com piso andável no cliente, e se o player entrar nelas (dodge/kite) o servidor
  começa a rejeitar tudo → preso num bolsão. Corrigido com `RX.inRoom` + `RX.dirSafe` (setDir puxa para o
  centro da sala quando o próximo passo sai dos limites com margem 0.9) e clamp do alvo em `moveToward`
  fora de `advance/exit`.
- Testado ao vivo (drift, hard): 1 → 2 → 3 pelas pontes em L, fases flank/backstab no shieldbearer,
  `loopErr` nil. (Dois runs anteriores ficaram presos justamente por terem entrado na sala vizinha.)

## v1.4 — fork index fix (RoomId) + porta de saída da sala do boss

- **Bug do "se perdeu"**: em pisos com fork o `RoomIndex` do servidor conta POSIÇÕES do caminho
  principal (o ramo pulado não avança o índice), não a linha de `floor.rooms`. Exemplo real: servidor
  `RoomIndex=7, RoomId="scorpion_den"` enquanto `floor.rooms[7] = sunken_court` e `rooms[8] = scorpion_den`.
  O script usava `floor.rooms[RoomIndex]` → limites de sala errados (clamp puxava pra sala errada), spikes
  da sala errada, `nextBridge`/`nextRoom` errados → o bot ia parar no fundo da sala e ficava oscilando.
- Correção: `RX.info()` resolve o índice local pelo `RoomId` (`floor.rooms[i].id == RoomId`); `info.pathPos`
  guarda o índice do servidor (status expõe `pathPos` além de `roomIndex`).
- Fase `exit` (última sala/boss): antes ia para `(0, z-8)` — no golem_arena (cx=-10.5) isso colava na parede
  a 10 u da porta. Agora vai para `(room.cx, room.z0 - 8)` = porta de saída da sala (com `DoorOpen=true`
  depois do boss), e continua desviando de warns no caminho.
- Testado ao vivo (desert hard, piso `climb` com fork, 1→3→4→5→6→7→8→9): shieldbearers com flank/backstab,
  miniboss, boss Sand Golem morto (loot do baú, ouro 4452→5195), saída concluída, volta pro hub e run
  seguinte iniciada sozinha; 6 itens vendidos, `loopErr` nil.
