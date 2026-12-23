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
