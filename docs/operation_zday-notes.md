# Operation Z-Day — notas de análise e exploits (21/12/2026)

- Lobby placeId `137591092988284`, partida placeId `83114359505103` (placeVersion 32), universeId `10774046818`.
- Remotes em `ReplicatedStorage.Remotes`. HUD/GUIs `ZY_*` no PlayerGui. Zumbis em `workspace.ZY_Zombies` (Model com Humanoid; containers `ZY_Thralls`/`ZY_Revealed`).
- Script do jogo: `games/operation_zday.lua` (abas Combat, ESP, Match, Lobby, Player, Config; controle `FrutuosoZDayControl`).

## Exploits testados ao vivo

| Teste | Resultado |
| --- | --- |
| `LocalPlayer:SetAttribute("NoAmmo", true)` + tiro contínuo | **Funciona (cliente)** — pente travou em 35/35 durante ~4 s de fogo automático, sem recarregar. |
| `ReloadMul`/`QuickReload = 0.05` + `Reload:FireServer()` | **Funciona (cliente)** — recarga completou em ~0,06 s. |
| `RecoilMul = 0` | Aplicado no cliente (sem recuo). |
| `Pierce = N` | Aplicado no cliente (balas atravessam; dano múltiplo depende dos hit reports por tiro válido). |
| Spam de `Fire:FireServer({w,o,d,e,s})` com sequência falsa | **Bloqueado** — servidor ignora tiros com `s` fora da sequência registrada (0 dano/0 kills). |
| `BulletHit:FireServer({{shot,pellet,id,region,pos}})` com `shot` forjado | **Bloqueado** — 30 hits "Head" em id real → +0 dano, +0 kills. |

Conclusão: o servidor valida a sequência de tiros e só aceita `BulletHit` de tiros registrados via `Fire`.
O caminho confiável é manter os tiros reais do cliente (Fire legítimo) e usar atributos locais que o
WeaponController confia: `NoAmmo`, `ReloadMul`, `QuickReload`, `RecoilMul`, `Pierce`.

Atenção: o jogo tem `Admin`, `CheatLog` e `CheatBans` no cliente; usar conta alt.
