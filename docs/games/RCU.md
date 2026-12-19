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
- `debug.getproto(frame.setupFrames, 2, true)` devuelve una tabla con los closures ACTIVOS de ese prototipo. Con el menú Teleport cerrado no hay ninguno
  (T6/T7); con el menú abierto aparecen. El número y los IDs varían mucho según la sesión y el estado del menú (ver T1–T8); el catálogo tiene 61 mapas.
- En cada callback: upvalue 2 = ID del mapa (número); upvalue 3 = definición del mapa (name, cframe, machines, skipTier, ...).
  Todos los closures vistos tienen exactamente 5 upvalues (T4 para el mapa 0; T7 `maxUp=5` en los 12 con el menú abierto).
- Constantes del proto #2: cframe, teleportToPosition, getData, explorerHints, hint2, explorerMysteryCompleted, setLastTeleport, Fire.
- Christmas Event = mapa ID 0 (su callback captura 0 y su definición se llama "Christmas Event").
- Prueba real: `pcall(fn)` sin argumentos sobre el callback con `ups[2] == 0` teletransportó desde Fire Kingdom con el menú
  cerrado. Resultado medido: `ok true nil distancia 10` (3 s después). (Una sola prueba, un solo origen; el menú pudo haberse abierto antes en esa sesión,
  no quedó registrado.)
- El proto #1 de setupFrames corresponde a MÁQUINAS (canTeleport, createMessagePopup, mensaje "You cannot teleport here yet!"), no a mapas.

### Diagnósticos T1–T8 (solo lectura; horas de la consola del usuario)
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
  - Hay pares de líneas con el mismo `total` y `RCU-T5 fin` aparece dos veces (10:27:14 y 10:27:15): dos copias del script corrieron a la vez.
  - No se registró qué acciones hizo el usuario ni cuándo. `t=` se aproxima al tiempo real (t=22s a las 10:26:05, 22 s después del arranque), pero las líneas de las dos copias van intercaladas.
- 10:31:22 T6: `total=0 ids=0 maxUp=0 idsDivergentes=0`. Sin closures (~5 min después de los 837 de T5; el menú no se veía abierto en la captura).
  El "0 divergentes" NO significa que las copias sean iguales: no había nada que comparar.
- T7 (misma sesión; `vis` = `PlayerGui.MainUI.Menus.TeleportFrame.Visible`, que coincidió con el estado del menú):
  - 10:33:41, menú cerrado: `vis=false total=0 ids=0` → `SIN-CLOSURES`.
  - 10:37:05, menú abierto (pestaña del globo, ~2 s tras abrirlo): `vis=true total=12 ids=12 conCopias=0 maxUp=5` → `SIN-COPIAS`. Los IDs no se imprimieron.
  - Conclusión verificada: en esta sesión, con el menú cerrado no hay callbacks de mapa y al abrirlo aparecen 12 (uno por ID, sin copias).
- 19:00:47 T8 (otra sesión, menú abierto sin tocar pestañas): `ids(17) 0..16`. Es decir, esta vez el menú se abrió con los mapas 0–16 (en T7 fueron 12): la pestaña inicial
  no es siempre la misma.
- T8, claves del módulo `TeleportFrame` (es un Component: `Tag:string`, metatabla con `__index`):
  - funciones propias: `Construct`, `Start`, `buttons`, `closed`, `hasUnlockedMapInWorld`, `opened`, `removeFrames`, `setupFrames`, `teleportToPosition`;
  - tablas/otros: `Started`, `Stopped`, `__index`, `__tostring`, `Symbol(Ancestors|Components|Extensions|InstancesToComponents|LockConstruct|Started|Trove)`, `Tag`.
  - Metatabla (la línea pudo quedar cortada por la captura): `Construct`, `Destroy`, `FromInstance`, `GetAll`, `GetComponent`, `Start`, `Stop`, `WaitForInstance`, `__index`, `_instantiate`, `_setup`, `new`.
  - Las firmas (argumentos) de estas funciones NO se han recuperado.
- Ruta de UI confirmada: `PlayerGui.MainUI.Menus.TeleportFrame` (propiedad Visible) y `...TeleportFrame.Main.List.Holder` (ScrollingFrame, por un mensaje de error de consola).
- Consola del 18:55 (otra sesión): aviso `RunService:UnbindFromRenderStep removed different functions with same reference name eggPositions 2 times`, un segundo después de
  `BrawlEmpire: icono no registrado: repeat`. Origen del `eggPositions` NO identificado (podría ser el juego o el hub). La búsqueda de código de GitHub no devolvió resultados (índice incompleto).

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
- Con el menú cerrado devuelve "No native teleport callback ... open the Teleport menu once and try again": T6/T7 confirman que ese caso ocurre.
  Su comentario ("un callback por mapa desbloqueado") sigue sin respaldo.

## INFERIDO (no tratar como hecho)
- Los nombres `opened`, `closed`, `setupFrames`, `removeFrames` sugieren este ciclo: al abrirse el menú se construyen las filas (y con ellas los callbacks) y al cerrarse se
  eliminan. Encaja con T6/T7 (0 cerrado, 12 abierto) pero NO está probado ni se sabe qué llama a qué.
- Hipótesis de trabajo sobre los duplicados (coherente con T1–T8, NO probada): cada reconstrucción de filas (abrir el menú y, probablemente, mostrar la pestaña de un mundo)
  añade closures nuevos; los viejos siguen vivos hasta recolectarse. Encaja con T1 12→24, T3 ×3, T5 con los 61 IDs y T7 0/12.
- `hasUnlockedMapInWorld` parece una comprobación nativa de mapas desbloqueados por mundo; argumentos y resultado desconocidos.
- CORREGIDO: la idea "los mapas bloqueados no tienen callback vivo (17 de 61)" NO está respaldada: esos 17 eran probablemente una sola pestaña (IDs 0–16).
  Qué pasa con un mapa bloqueado no se ha probado (la cuenta de pruebas parece tenerlo casi todo desbloqueado; haría falta una cuenta secundaria).
- Los saltos de `ids` en T5 (17, +13, +19, +12) suman 61 y podrían ser mundos enteros añadidos uno tras otro; no se sabe si fue el juego o acciones del usuario.
- Si las copias comparten todos sus upvalues, elegir cualquiera ejecuta el mismo código sobre el mismo estado. Solo visto en 4 IDs y 2 copias (T5).
- Las filas del menú se crean dinámicamente: un error de consola (20:08:22, script del usuario/executor) indica que un hijo terminado en "Kingdom" no existía
  en `...List.Holder` en ese momento. Una sola observación.
- El huevo Christmas 2026 pertenece al mapa 0: se resuelve por nombre ("Christmas Event"), no por un campo `requiredMap`.
- El callback de mapa llama a `teleportToPosition` con su cframe y actualiza estado de exploración (setLastTeleport/hints),
  deducido de las constantes; el contrato exacto de argumentos de `teleportToPosition` no se recuperó.
- El componente de botón propio (setupFrames upvalue 5; métodos allowedToClick, buttonEventFired, buttonUp, new...) conecta el
  click al callback; por eso `Activate`/`firesignal` no funcionaban. No verificado en detalle.

## DESCONOCIDO / PENDIENTE
- Si es seguro y útil llamar a `opened`/`setupFrames`/`buttons` desde el hub: se desconocen sus argumentos y efectos. NO invocar sin recuperarlos; mientras tanto el hub
  debe pedir al usuario que abra el menú Teleport.
- Qué pestaña abre el menú por defecto (0–16 en T8; 12 IDs en T7) y qué IDs aparecen al cambiar de pestaña.
- Origen y efecto del aviso `eggPositions` (posible doble `BindToRenderStep`): relevante para el objetivo B (no duplicar conexiones). Hay que localizar quién lo enlaza.
- Si en una sesión recién unida, sin haber abierto nunca el menú, hay callbacks (T5 empezó 17 s tras unirse pero ya con 34 closures; no se sabe si el menú se había abierto).
- Si todas las copias de cada mapa comparten los mismos upvalues (cuando haya copias).
- Si un callback de un mapa bloqueado teletransporta o el juego lo rechaza (requiere cuenta secundaria); el caso C de la tabla depende de ello.
- Qué callbacks existen en las 4 pestañas del menú (globo, cohete, isla, reloj); la del reloj es el "filtro cuarto".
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
- Consecuencia de T6/T7: `MapNav.nativeCallback` solo encuentra callbacks si el menú Teleport está abierto (y, por la hipótesis, en la pestaña del mundo del mapa).
  El mensaje actual ("abre el menú una vez") es necesario, pero puede ser insuficiente para mapas de otro mundo.
- Riesgo conocido sin corregir: con copias duplicadas, `nativeCallback` elige el primer closure que coincide; el elegido no está determinado.

## Pruebas pendientes en Delta (no se han ejecutado)
Precondición provisional: antes de A/B, abrir el menú Teleport en la pestaña del mundo del mapa objetivo (ver hipótesis).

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
- RCU-T5 (vigilancia de 90 s): corrió por duplicado y no registra las acciones del usuario. Futuros diagnósticos: una sola ejecución, una sola muestra con hora real
  (`os.date`) y una sola acción del usuario por ejecución.
- RCU-T6: con `total=0` imprimía `idsDivergentes=0`, que se lee como "todo igual" cuando no había datos. Los diagnósticos deben dar un veredicto explícito que distinga "sin datos" de "iguales".
- Encadenar diagnósticos sin pasar a las pruebas funcionales: tras T8 hay base suficiente para probar el hub (casos A–F); no añadir más diagnósticos sin una pregunta que bloquee esas pruebas.
