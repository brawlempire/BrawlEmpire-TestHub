# PERFIL DE JUEGO: Rebirth Champions: Ultimate (RCU)

Leer junto con `docs/METHODOLOGY.md` (obligatoria). Última actualización: 2026-12-18.

## Datos generales
- Juego: Rebirth Champions: Ultimate · PlaceId 74260430392611 · UniverseId 7178032757 · versión 0.2.24-test
- Executor: Delta 1.1, Android (Infinix X670). Confirmado en Delta: getconstants, getupvalues, getproto(s), getgc,
  decompile (falla con scripts del juego), getscriptbytecode, writefile, getconnections.
- Framework: Knit. Controllers en `Players.LocalPlayer.PlayerScripts.Client.Controllers`; UI en
  `PlayerScripts.Client.Components.UI.Frames`; datos en `ReplicatedStorage.Shared` (List.Pets.Eggs, etc.).
- Repo `brawlempire/BrawlEmpire-TestHub`, rama `test/rcu-module-sync`. Módulo: `Modules/RCU.module.lua`.
  `testhub.lua` (línea ~3041) carga el módulo desde una URL con SHA fijo.

## VERIFICADO
### Callbacks nativos de mapas (descubrimiento principal)
- `TeleportFrame.setupFrames` (2 args) tiene prototipos anidados. El #2 contiene los callbacks de mapas.
- `debug.getproto(frame.setupFrames, 2, true)` devuelve una tabla con los callbacks ACTIVOS (17 vivos observados; el catálogo tiene 61 mapas).
- En cada callback: upvalue 2 = ID del mapa (número); upvalue 3 = definición del mapa (name, cframe, machines, skipTier, ...).
- Constantes del proto #2: cframe, teleportToPosition, getData, explorerHints, hint2, explorerMysteryCompleted, setLastTeleport, Fire.
- Christmas Event = mapa ID 0 (su callback captura 0 y su definición se llama "Christmas Event").
- Prueba real: `pcall(fn)` sin argumentos sobre el callback con `ups[2] == 0` teletransportó desde Fire Kingdom con el menú
  cerrado. Resultado medido: `ok true nil distancia 10` (3 s después). (Una sola prueba, un solo origen.)
- El proto #1 de setupFrames corresponde a MÁQUINAS (canTeleport, createMessagePopup, mensaje "You cannot teleport here yet!"), no a mapas.

### Datos
- Catálogo de mapas: 61 entradas, IDs 0–60 (0 = Christmas Event, 1 = Spawn, 60 = Fire Kingdom). Campos vistos: name, cframe,
  background, color, machines, night, quests, skipTier, icon, customAtmosphere (varían por entrada).
- `MapController`: métodos getCurrentMap(2 args), setCurrentMap(2), hasVisitedMap(2). El hub lee el catálogo desde los upvalues de getCurrentMap.
  setCurrentMap contiene `_currentMapId`, `onMapChange`, `Fire`: cambia estado, NO se ha demostrado que mueva al jugador.
- Lista de huevos: `ReplicatedStorage.Shared.List.Pets.Eggs`. Campos vistos: cost, pets, requiredMap, currency.
  Ejemplo: `Steampunk` → requiredMap 14 → entrada de catálogo name "Steampunk" (con cframe).
- Egg `Christmas 2026`: no tiene `requiredMap` (campos: cost, currency, pets).
- `TeleportFrame.teleportToPosition` (3 args): constantes getHRP, teleport, isDebounced, setDebounce, closeAllFrames, transitionIn,
  PivotTo, setCamera, transitionOut, leaveSecretWorld, removeDebounce; upvalues: catálogo, utilidades, Player, debounce controller,
  UIController, controller con MapController, RunService, MountController.

### Funciones del hub (según el usuario)
- "Travel to selected egg" y "Auto Hatch" funcionan. La navegación nativa por la UI de Teleport (manual) funciona.

## INFERIDO (no tratar como hecho)
- Los mapas bloqueados no tienen callback vivo (17 de 61 vivos). Por eso "sin callback" se trata como no disponible.
- El huevo Christmas 2026 pertenece al mapa 0: se resuelve por nombre ("Christmas Event"), no por un campo `requiredMap`.
- El callback de mapa llama a `teleportToPosition` con su cframe y actualiza estado de exploración (setLastTeleport/hints),
  deducido de las constantes; el contrato exacto de argumentos de `teleportToPosition` no se recuperó.
- El componente de botón propio (setupFrames upvalue 5; métodos allowedToClick, buttonEventFired, buttonUp, new...) conecta el
  click al callback; por eso `Activate`/`firesignal` no funcionaban. No verificado en detalle.

## DESCONOCIDO / PENDIENTE
- Si los callbacks existen antes de abrir el menú Teleport por primera vez en la sesión (el mensaje del hub pide abrirlo si no hay callback).
- Si `MapController.getCurrentMap` cambia tras el teleport nativo (el hub confirma por mapa actual O por distancia).
- Comportamiento desde otros mapas de origen, con montura, en mundos secretos, con debounce o cooldown.
- Radio de llegada de 100 studs: PROVISIONAL (una medición de 10 studs); necesita más mediciones.
- Internos de EggController (`openEgg`, `autoHatch`, `teleportToEgg`, `getEggModel`) y del Index: no inspeccionados en esta fase.
- Qué acciones del Index dependen del servidor.

## Estado de integración del teleport nativo en "Go to egg's map"
- Cambios definidos en `Modules/patches/RCU_native_teleport.patch.lua` (versión inicial, commit f4bba03) y aplicados por
  `Modules/RCU.loader.lua` (vigente; añade `MapNav.ARRIVAL_RADIUS` provisional). El loader carga `Modules/RCU.module.lua` del
  commit cc6f27b y aplica 6 ediciones con ancla única; si alguna ancla falla, NO aplica nada y carga la versión antigua con aviso.
- `RCU.module.lua` en sí no se ha reescrito (190 KB; las herramientas de GitHub solo permiten reemplazo completo).
- Para que el hub lo cargue, `testhub.lua` línea ~3041 debe apuntar a `Modules/RCU.loader.lua` (ver instrucciones en el commit final).
- Se elimina Activate/firesignal/callbacks de botones SOLO de la ruta Go to egg's map; Auto Hatch y diagnósticos conservan los suyos.

## Pruebas pendientes en Delta (no se han ejecutado)
| Caso | Resultado esperado |
|---|---|
| A. Christmas 2026 desde otro mapa | Teletransporta al mapa 0 y confirma llegada |
| B. Huevo normal con requiredMap (p. ej. Steampunk=14) | Teletransporta al mapa 14 si está desbloqueado |
| C. Mapa sin callback (bloqueado) | Mensaje claro, sin movimiento |
| D. Sin huevo seleccionado | Mensaje "Select an egg first", sin acción |
| E. Ya en el mapa del huevo | No teletransporta; confirma "On map" |
| F. Regresión: Travel to selected egg y Auto Hatch | Siguen funcionando |

## NO FUNCIONÓ (no repetir)
- `Click:Activate()` y `firesignal` sobre los botones nativos de mapa.
- Diagnóstico previo que usaba `getproto(..., true)` pero descartaba el resultado (es una tabla, no una función).
- `decompile` de scripts del juego: "failed to get script bytecode".
- Intentar reescribir archivos de ~190–288 KB con las herramientas de GitHub (reemplazo completo, riesgo de corrupción).
