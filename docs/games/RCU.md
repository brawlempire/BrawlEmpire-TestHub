# PERFIL DE JUEGO: Rebirth Champions: Ultimate (RCU)

- PlaceId 74260430392611 · UniverseId 7178032757 · versión 0.2.24-test
- Executor: Delta 1.1, Android (Infinix X670). Capacidades confirmadas: getconstants, getupvalues, getproto(s), getgc,
  decompile (falla con scripts del juego), getscriptbytecode, writefile, getconnections.
- Framework: Knit. Controllers en Players.LocalPlayer.PlayerScripts.Client.Controllers; UI en
  PlayerScripts.Client.Components.UI.Frames; datos en ReplicatedStorage.Shared (List.Pets.Eggs, etc.).
- Repo brawlempire/BrawlEmpire-TestHub, rama test/rcu-module-sync. Módulo: Modules/RCU.module.lua.
  testhub.lua (línea ~3041) carga el módulo desde un commit fijo.

## VERIFICADO
### Teleport nativo por mapa
- TeleportFrame.setupFrames (2 args) tiene protos anidados; el #2 (`debug.getproto(frame.setupFrames, 2, true)`) devuelve
  los callbacks activos de cada mapa (se observaron 17 vivos para 61 mapas).
- Cada callback captura el ID del mapa en upvalue 2 y la definición del mapa (name, cframe, machines...) en upvalue 3.
- Christmas Event = mapa ID 0. Invocar con `pcall(fn)` (sin argumentos) teletransportó desde Fire Kingdom con el
  menú cerrado: resultado `ok true nil distancia 10`.
- El proto #1 de setupFrames corresponde a MÁQUINAS (canTeleport, createMessagePopup), no a mapas.
- Egg → mapa: List.Pets.Eggs[egg].requiredMap (p. ej. Steampunk = 14). Christmas 2026 no tiene requiredMap;
  su mapa es el 0.

## INFERIDO
- Los mapas bloqueados no tienen callback vivo (17 de 61). No verificado.
- teleportToPosition(3 args) mueve con PivotTo; contrato exacto de argumentos no recuperado
  (constantes: getHRP, teleport, isDebounced, setDebounce, closeAllFrames, transitionIn, PivotTo, setCamera,
  transitionOut, leaveSecretWorld, removeDebounce). No hace falta llamarla directamente.

## PENDIENTE
- Integrar el callback en "Go to egg's map": ver Modules/patches/RCU_native_teleport.patch.lua (no aplicado aún)
  y actualizar el SHA del loader en testhub.lua.
- Probar: Christmas 2026 desde otro mapa, huevo con requiredMap, mapa bloqueado, sin huevo seleccionado.
- Index, Egg Detection, Travel to selected egg y Auto Hatch: aplicar la metodología.

## NO FUNCIONÓ (no repetir)
- Click:Activate() y firesignal sobre los botones nativos de mapa: el juego usa un componente de botón propio y no teletransportaba.
- Diagnóstico anterior que usaba getproto(..., true) pero descartaba el resultado por esperar una function en vez de una tabla.
- decompile de scripts del juego: "failed to get script bytecode".
