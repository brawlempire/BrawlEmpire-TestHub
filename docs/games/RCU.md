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
- `debug.getproto(frame.setupFrames, 2, true)` devuelve una tabla con los closures ACTIVOS de ese prototipo. El número y los IDs varían
  mucho según la sesión (ver diagnósticos T1–T5 abajo); el catálogo tiene 61 mapas.
- En cada callback: upvalue 2 = ID del mapa (número); upvalue 3 = definición del mapa (name, cframe, machines, skipTier, ...).
- Constantes del proto #2: cframe, teleportToPosition, getData, explorerHints, hint2, explorerMysteryCompleted, setLastTeleport, Fire.
- Christmas Event = mapa ID 0 (su callback captura 0 y su definición se llama "Christmas Event").
- Prueba real: `pcall(fn)` sin argumentos sobre el callback con `ups[2] == 0` teletransportó desde Fire Kingdom con el menú
  cerrado. Resultado medido: `ok true nil distancia 10` (3 s después). (Una sola prueba, un solo origen.)
- El proto #1 de setupFrames corresponde a MÁQUINAS (canTeleport, createMessagePopup, mensaje "You cannot teleport here yet!"), no a mapas.

### Diagnósticos T1–T5 (solo lectura; horas de la consola del usuario)
- 20:15:25 T1, menú en la pestaña con mapas 49–60 (el usuario la llama World 4): `callbacks=12`, un closure por ID 49..60.
- 20:15:29 T1 otra vez: `callbacks=24`, cada ID 49–60 ×2.
- 20:22:56 T2: `total=12 ids=12 dupIds=0`, upvalue 2 numérico en los 12.
- 20:25:29 T3, menú en la pestaña con mapas 0..16 (World 1): `total=51`. Salida cortada por la consola; se leen IDs 0..13, cada uno ×3.
  "17 mapas × 3 = 51" es aritmética, no lectura completa. No aparecen IDs 49–60 en la parte visible.
- 20:30:54 T4, mapa 0: `copies=1`. El closure tiene 5 upvalues: 1 table, 2 number, 3 table, 4 table, 5 table. Ninguno es un Instance.
- Serie de copias por mapa: 1 → 2 → 1 → 3 → 1 (T1…T4). Los duplicados aparecen en ráfagas y desaparecen en minutos.
- T5 (sesión nueva; el log muestra "ReplicaClient: Initial data received" a las 10:25:26 y T5 empezó 17 s después; vigilancia cada 2 s):
  - Arranque: `total=34 ids=17 dupIds=17` (2 closures por mapa ya en la primera muestra).
  - Después: `ids` 17 → 30 → 49 → 61; `total` 34 → 64 → 83 → 177 → 190 → 316 → 392 → 449 → 592 → 643 → 752 → 794 → 813 → 837 en unos 22 s,
    con `dupIds=61`. O sea: llegaron a existir closures para los 61 IDs del catálogo y ~14 copias por mapa de media.
  - En los 4 IDs comparados (id8, id14, id1, id53; solo las 2 primeras copias de cada uno), los upvalues 1, 3, 4 y 5 son el MISMO objeto (`=`).
  - Hay pares de líneas con el mismo `total`: al menos dos copias del script corrieron a la vez (cada una imprime solo al cambiar su estado).
  - No salió la línea final `RCU-T5 fin`; el log termina a los 22 s. No se registró qué acciones hizo el usuario ni cuándo; `t=` no coincide con las horas de la consola.
- Ruta de UI confirmada por un mensaje de error de consola: `PlayerGui.MainUI.Menus.TeleportFrame.Main.List.Holder` (ScrollingFrame).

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

### Código del overlay (revisión estática del loader, no ejecutada)
- `MapNav.nativeCallback` se invoca una vez por viaje desde `MapNav.activate` (no hay temporizador en el overlay). Recorre con `pairs` los closures
  de `getproto(..., true)` y devuelve el primero con upvalue 2 == mapId, upvalue 3.cframe CFrame y (si aplica) nombre esperado.
- Su comentario y su mensaje de error asumen "un callback por mapa desbloqueado" y "puede estar bloqueado; abre el menú". T5 no respalda esa suposición.

## INFERIDO (no tratar como hecho)
- CORREGIDO: la idea anterior "los mapas bloqueados no tienen callback vivo (17 de 61)" NO está respaldada. Probablemente esos 17 eran una sola pestaña de
  mundo (IDs 0–16 son 17 mapas). T5 mostró closures para los 61 IDs. Qué pasa con mapas bloqueados no se ha probado (la cuenta de pruebas parece tenerlo
  casi todo desbloqueado; necesitaría cuenta secundaria).
- CORREGIDO: "los callbacks vivos corresponden solo al mundo mostrado" fue cierto en T1–T4, pero T5 lo contradice como regla. Hipótesis: el juego
  construye las filas de todos los mundos y, con el tiempo, los closures de pestañas no mostradas se recolectan. No probado.
- Los saltos de `ids` en T5 (17, +13, +19, +12) suman 61 y podrían ser mundos enteros añadidos uno tras otro; no se sabe si fue el juego o acciones del usuario.
- Los closures duplicados serían restos de construcciones anteriores de las filas que siguen vivos hasta recolectarse; el contador crece mientras el juego
  los crea más rápido de lo que se limpian. No se descarta que el sondeo repetido de T5 influya (no probado).
- Si las copias comparten todos sus upvalues, elegir cualquiera ejecuta el mismo código sobre el mismo estado (mismo prototipo y mismos objetos capturados).
  Solo comprobado en 4 IDs y 2 copias.
- Las filas del menú se crean dinámicamente: un error de consola (20:08:22, script del usuario/executor) indica que un hijo terminado en "Kingdom" no existía
  en `...List.Holder` en ese momento. Una sola observación.
- El huevo Christmas 2026 pertenece al mapa 0: se resuelve por nombre ("Christmas Event"), no por un campo `requiredMap`.
- El callback de mapa llama a `teleportToPosition` con su cframe y actualiza estado de exploración (setLastTeleport/hints),
  deducido de las constantes; el contrato exacto de argumentos de `teleportToPosition` no se recuperó.
- El componente de botón propio (setupFrames upvalue 5; métodos allowedToClick, buttonEventFired, buttonUp, new...) conecta el
  click al callback; por eso `Activate`/`firesignal` no funcionaban. No verificado en detalle.

## DESCONOCIDO / PENDIENTE
- Si todas las copias de cada mapa comparten los mismos upvalues (T6 propuesto).
- Si los callbacks existen antes de abrir el menú Teleport por primera vez en la sesión. Ninguna lectura registró si el menú se había abierto antes.
- Qué acción o proceso crea los duplicados y cuánto tardan en desaparecer; si el sondeo de diagnóstico los influye.
- Qué callbacks existen en las 4 pestañas del menú (globo, cohete, isla, reloj); la del reloj es el "filtro cuarto".
- Si un callback de un mapa bloqueado teletransporta o el juego lo rechaza (requiere cuenta secundaria); el caso C de la tabla depende de ello.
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
- Riesgo conocido sin corregir: `MapNav.nativeCallback` elige el primer closure que coincide; con cientos de copias el elegido no está determinado.
  Se mantiene sin cambios mientras no se pruebe que las copias son equivalentes (T6) o que alguna falla.
- Pendiente de texto (no urgente): el mensaje "puede estar bloqueado; abre el menú" asume algo que T5 no respalda.

## Pruebas pendientes en Delta (no se han ejecutado)
| Caso | Resultado esperado |
|---|---|
| A. Christmas 2026 desde otro mapa | Teletransporta al mapa 0 y confirma llegada |
| B. Huevo normal con requiredMap (p. ej. Steampunk=14) | Teletransporta al mapa 14 si está desbloqueado |
| C. Mapa bloqueado (cuenta secundaria) | Se desconoce: puede no haber callback o el juego rechazarlo |
| D. Sin huevo seleccionado | Mensaje "Select an egg first", sin acción |
| E. Ya en el mapa del huevo | No teletransporta; confirma "On map" |
| F. Regresión: Travel to selected egg y Auto Hatch | Siguen funcionando |

## NO FUNCIONÓ (no repetir)
- `Click:Activate()` y `firesignal` sobre los botones nativos de mapa.
- Diagnóstico previo que usaba `getproto(..., true)` pero descartaba el resultado (es una tabla, no una función).
- `decompile` de scripts del juego: "failed to get script bytecode".
- Intentar reescribir archivos de ~190–288 KB con las herramientas de GitHub (reemplazo completo, riesgo de corrupción).
- Primera versión de RCU-T2: filtraba por IDs fijos (49, 60) y no imprimía nada si no los encontraba; salida vacía sin información. Los diagnósticos deben imprimir siempre una cabecera.
- RCU-T4 (comparar copias del mapa 0): cuando se ejecutó solo había 1 copia, y su comprobación "Instance vivo/muerto" no aplica porque los upvalues del closure son tables/number.
- Imprimir listas largas de IDs en una sola línea: la consola de Delta/Roblox las corta en el borde (T3).
- RCU-T5 (vigilancia de 90 s): no registra las acciones del usuario, usa un `t=` que no se correlaciona con la hora de la consola, y corrió por duplicado. Para
  diagnósticos futuros: una sola ejecución, una sola muestra o con marca de hora real (`os.time`), y pedir al usuario una sola acción por ejecución.
