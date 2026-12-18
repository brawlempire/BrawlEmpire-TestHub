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
- `debug.getproto(frame.setupFrames, 2, true)` devuelve una tabla con los callbacks ACTIVOS (17 vivos observados en una sesión anterior; el catálogo tiene 61 mapas). El número de vivos depende de la sesión/estado del menú (ver "Sesión World 4" abajo).
- En cada callback: upvalue 2 = ID del mapa (número); upvalue 3 = definición del mapa (name, cframe, machines, skipTier, ...).
- Constantes del proto #2: cframe, teleportToPosition, getData, explorerHints, hint2, explorerMysteryCompleted, setLastTeleport, Fire.
- Christmas Event = mapa ID 0 (su callback captura 0 y su definición se llama "Christmas Event").
- Prueba real: `pcall(fn)` sin argumentos sobre el callback con `ups[2] == 0` teletransportó desde Fire Kingdom con el menú
  cerrado. Resultado medido: `ok true nil distancia 10` (3 s después). (Una sola prueba, un solo origen.)
- El proto #1 de setupFrames corresponde a MÁQUINAS (canTeleport, createMessagePopup, mensaje "You cannot teleport here yet!"), no a mapas.

### Sesión World 4 (diagnósticos RCU-T1 / RCU-T2, solo lectura, 2026-12)
- Con el menú Teleport en World 4 (mapas 49–60): T1 dio `callbacks=12 ids=49..60` (un closure por ID).
- Una segunda ejecución de T1, 4 s después (20:15:29), dio `callbacks=24`: cada ID 49–60 aparecía 2 veces.
- Una ejecución posterior de T2 (20:22:56, ~7 min después) dio `total=12 ids=12 dupIds=0`, con el upvalue 2 numérico en los 12.
  Es decir: los duplicados NO persisten; fueron transitorios.
- Solo hubo callbacks para los mapas 49–60, no para todos los mapas desbloqueados.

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
- Los callbacks vivos corresponden solo al mundo mostrado en el menú (en la sesión World 4: solo 49–60). Deducido de la coincidencia
  de IDs; no probado con otras pestañas. Si es cierto, un mapa desbloqueado de otro mundo puede aparecer como "sin callback".
- Los 24 closures de T1 serían filas de una construcción anterior del menú que seguían vivas hasta limpiarse o recolectarse.
  No se sabe qué hizo el usuario entre T1 y la segunda ejecución, ni cuál de los dos closures duplicados es el vigente.
- El huevo Christmas 2026 pertenece al mapa 0: se resuelve por nombre ("Christmas Event"), no por un campo `requiredMap`.
- El callback de mapa llama a `teleportToPosition` con su cframe y actualiza estado de exploración (setLastTeleport/hints),
  deducido de las constantes; el contrato exacto de argumentos de `teleportToPosition` no se recuperó.
- El componente de botón propio (setupFrames upvalue 5; métodos allowedToClick, buttonEventFired, buttonUp, new...) conecta el
  click al callback; por eso `Activate`/`firesignal` no funcionaban. No verificado en detalle.

## DESCONOCIDO / PENDIENTE
- Si los callbacks existen antes de abrir el menú Teleport por primera vez en la sesión (el mensaje del hub pide abrirlo si no hay callback).
  La ejecución de T1 en World 4 no registró si el menú se había abierto antes.
- Qué closure duplicado es el vigente cuando hay 2 por mapa (`MapNav.nativeCallback` devuelve el primer match de `pairs`, orden no garantizado) y si uno obsoleto teletransporta igual.
- Cuándo y por qué desaparecen los duplicados (limpieza del juego vs recolección de basura).
- Qué callbacks existen tras cambiar de pestaña/mundo en el menú Teleport.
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
- `testhub.lua` apunta a `Modules/RCU.loader.lua` desde el commit 1404193 (rama de pruebas).
- Se elimina Activate/firesignal/callbacks de botones SOLO de la ruta Go to egg's map; Auto Hatch y diagnósticos conservan los suyos.
- Riesgo conocido sin corregir: `MapNav.nativeCallback` elige el primer closure cuyo upvalue 2 coincide; con duplicados transitorios
  el elegido no está determinado. No se cambia hasta saber cuál es el vigente.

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
- Primera versión de RCU-T2: filtraba por IDs fijos (49, 60) y no imprimía nada si no los encontraba; salida vacía sin información. Los diagnósticos deben imprimir siempre una cabecera.
