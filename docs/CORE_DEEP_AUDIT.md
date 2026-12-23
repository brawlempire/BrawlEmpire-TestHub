# Auditoría profunda del Core — Brawl Empire

Fecha: 2026-12-18
Rama auditada: `test/rcu-module-sync`
HEAD auditado: `5a774cbbc95b841bb8d217c31c5d2bcd22a35020`
`testhub.lua` blob auditado: `db43dca1ede0919bde5e96c73c0d1be9e594fe08`

## Alcance y método

Auditoría estática de solo lectura del Core universal, ciclo de vida de módulos, transiciones de autorización y frontera con Universal Module Loader. Se leyeron `AGENTS.md`, `docs/METHODOLOGY.md`, `docs/games/RCU.md`, `docs/CORE_STABILITY.md`, `docs/CORE_AUDIT_NEXT.md`, `docs/UNIVERSAL_MODULE_LOADER.md`, el bloque Core de `testhub.lua` y los loaders.

No se modificó código de ejecución durante esta auditoría. No se tocaron `main`, `Modules/RCU.module.lua` ni `Modules/RCU.loader.lua`. No se desplegó ni publicó nada.

### Leyenda de certeza

- **VERIFICADO — fuente:** el comportamiento se desprende directamente del flujo actual del código.
- **INFERIDO — escenario:** consecuencia posible del flujo; requiere una prueba controlada en Delta para confirmar el comportamiento en runtime.
- **LATENTE:** configuración actual segura, pero el validador permite una configuración futura insegura o ambigua.

## Estado de correcciones — 2026-12-18

**Los seis hallazgos de este informe ya tienen corrección de código en `test/rcu-module-sync`.** No se han validado todavía en runtime los escenarios concurrentes ni los manifiestos negativos; el usuario debe probar el nuevo Hub en Delta antes de considerarlos cerrados operativamente.

Cambios:
- CORE-01: token de generación, cancelación de cargas obsoletas y revalidación de GameId/PlaceId/tier justo antes de activar.
- CORE-02: selección/resolución invalida cargas previas; una carga cancelada no puede confirmarse como activa. Si se vuelve a seleccionar mientras termina su limpieza, se encola una resolución.
- CORE-03: bloqueo por módulo durante `OnUnload` y `teardown`; una nueva carga espera a que termine la limpieza.
- CORE-04: copia profunda de definiciones al registrar, congelación recursiva cuando Luau ofrece `table.freeze`, y vistas de solo lectura para registry/order/active/state/loading. El estado activo se expone como booleano, no como instancia mutable.
- LOADER-01: manifiesto exige al menos una lista de IDs no vacía, densa y formada por enteros positivos; sin listas vacías como comodines; coincidencia GameId OR PlaceId coherente con el Core; rechaza rutas con `..`.
- CORE-05: `register()` conserva los dos primeros retornos por compatibilidad y añade el resultado de auto-carga como tercer/cuarto retorno (`loadOk, loadReason`).

Commits de código:
- Core: `373b2a99003b0c915833d7e97daab6e8dbdf0a19` (con commits de seguimiento de corrección).
- Loader endurecido: `8663bf4038b6ac964899709cad6be4ecc9b6bf3a`.
- Bootstrap del Hub fijado al loader nuevo: `3d727eeed79fe9ee2c94cd6fb3a42128558c59d5`.

**Estado:** correcciones aplicadas y revisadas estáticamente; pruebas runtime pendientes. No se afirma que los seis casos estén probados.

## Resumen ejecutivo

El Hub ya carga en Delta y el usuario confirmó que la transición Premium → Free funciona en su prueba normal, sin errores de consola. Eso valida el flujo habitual, pero no cubre cargas o descargas que estén suspendidas mientras cambia el tier o la selección.

Se encontraron problemas de concurrencia en el ciclo de vida del Core que merecen prioridad antes de añadir más módulos. La corrección debe diseñarse como una pequeña mejora del estado de carga/descarga, no como una reescritura del Core.

## Hallazgos

### CORE-01 — Una carga en curso puede activarse después de perder autorización o compatibilidad

**Prioridad: ALTA · VERIFICADO en fuente; escenario runtime INFERIDO**

Evidencia en `testhub.lua`:

- `Core.Modules.load` comprueba compatibilidad y tier al comienzo (aprox. líneas 1463–1465).
- Ejecuta `def.OnLoad` y cada `Tabs[].Build` dentro de una operación que puede ceder ejecución.
- Al terminar, limpia `M.loading[id]` y solo comprueba `Core.closed` o si el registro fue eliminado (aprox. líneas 1477–1497).
- No vuelve a comprobar `matches(def)` ni `Core.Auth.has(def.Tier)` antes de marcar el módulo como `active` (aprox. línea 1498).
- `deactivate()` descarga los módulos que aparecen en `activeList()`; una carga aún pendiente no aparece ahí. Después llama a `resolve()`.

**Escenario:** un módulo Premium entra en `OnLoad` y cede ejecución; Premium se revoca; la descarga no lo encuentra porque todavía no está en `active`; el resolver elige Free; cuando la carga Premium termina, el código actual todavía puede marcarla como activa. El escenario inverso también puede dejar activo un módulo Free después de que Premium haya sido restaurado.

La prueba normal Premium → Free del usuario fue correcta; no se ha probado este caso concurrente.

**Corrección recomendada:** introducir una generación/solicitud de carga que invalide cargas obsoletas al cambiar la selección o el tier, volver a comprobar autorización y compatibilidad justo antes de activar, y ejecutar limpieza completa si la carga quedó obsoleta.

**Regresión necesaria:** módulo de prueba con `OnLoad` suspendido; cambiar Free/Premium mientras está suspendido; al reanudar, verificar que solo quede activo el módulo autorizado y elegido, y que el obsoleto ejecute `OnUnload` y cleanups.

### CORE-02 — Una selección nueva no invalida cargas de módulos anteriores

**Prioridad: ALTA · VERIFICADO en fuente; escenario runtime INFERIDO**

`M.select` descarga otros módulos que ya están en `M.active`, pero no cancela cargas presentes en `M.loading`. `M.resolve` tiene el mismo límite: recorre los módulos activos y no invalida cargas pendientes. Al terminar, una carga anterior no comprueba si su solicitud fue reemplazada por otra selección.

**Escenario:** el módulo A empieza a cargar y cede ejecución; el usuario selecciona B; B termina y queda activo; A reanuda y también puede quedar activo. Esto contradice el comportamiento de selección/resolución que descarga los otros módulos.

**Corrección recomendada:** usar un identificador de generación o token de solicitud por selección/resolución. Una carga solo puede confirmarse si sigue perteneciendo a la solicitud vigente. La solución debe contemplar el caso en que la carga vigente ya está en curso para no dejar el módulo seleccionado sin reintento.

**Regresión necesaria:** suspender A en `OnLoad`, seleccionar B, reanudar A y verificar que A se limpie y B sea el único activo.

### CORE-03 — Se puede iniciar una recarga mientras la descarga anterior todavía limpia recursos

**Prioridad: MEDIA · VERIFICADO en fuente; escenario runtime INFERIDO**

`M.unload` elimina primero `M.active[id]`, después llama a `OnUnload` y finalmente ejecuta `teardown`. No marca el módulo como `unloading` ni bloquea `M.load` durante esa fase. Si `OnUnload` o un cleanup cede ejecución, otra llamada puede iniciar una nueva instancia del mismo módulo antes de que termine la limpieza anterior.

Como las pestañas se identifican con claves deterministas `Id/TabName`, la limpieza antigua podría coincidir con recursos creados por la nueva instancia.

**Corrección recomendada:** estado explícito de descarga o bloqueo por módulo hasta completar `OnUnload` y `teardown`; las llamadas concurrentes deben esperar o devolver un estado claro, sin crear otra instancia.

**Regresión necesaria:** `OnUnload` suspendido; intentar cargar el mismo Id antes de reanudar; verificar que no se creen instancias o pestañas duplicadas y que la limpieza anterior no destruya recursos nuevos.

### CORE-04 — La definición registrada permanece mutable

**Prioridad: MEDIA · VERIFICADO en fuente**

`M.register(def)` almacena la misma tabla recibida (`M.registry[def.Id] = def`). La validación se ejecuta solo al registrar, pero `matches`, tier y carga consultan posteriormente esa tabla. Además, `Core.Modules.registry`, `order`, `active`, `state` y `loading` están expuestos en la tabla pública `Core.Modules`.

Por tanto, código que conserve la definición o tenga acceso al Core puede cambiar después de la validación campos como `Tier`, `GameIds`, `PlaceIds`, `Tabs` o callbacks. `describe()` devuelve copias de los IDs, pero eso no protege la definición interna.

**Corrección recomendada:** normalizar y copiar la definición al registrarla; separar el estado privado de la superficie pública y exponer solo operaciones/consultas controladas. No tratar esta frontera como protección frente a código de módulo malicioso: los módulos descargados siguen siendo código de confianza del proyecto.

**Regresión necesaria:** mutar la tabla original después de registrar y comprobar que no cambian compatibilidad, tier, pestañas ni callbacks internos.

### LOADER-01 — El validador del manifiesto permite entradas que se comportan como comodines

**Prioridad: MEDIA · LATENTE**

En `Modules/Universal.loader.lua`:

- `validEntry` solo comprueba que al menos uno de `GameIds` o `PlaceIds` sea una tabla; no exige una lista no vacía ni valida que sus elementos sean enteros positivos.
- `matches` considera que una lista ausente, de tipo incorrecto o vacía coincide con cualquier experiencia.

Una entrada accidental como `GameIds = {}` sin `PlaceIds` puede superar la validación y hacer que el loader descargue y ejecute el entrypoint en cualquier juego antes de que `Core.Modules.register` valide la definición interna.

**Estado actual:** el manifiesto RCU revisado contiene GameId y PlaceId numéricos positivos, por lo que no presenta este problema en la configuración actual.

**Corrección recomendada:** exigir al menos una lista no vacía, validar cada ID como entero positivo, rechazar listas dispersas o tipos incorrectos y no interpretar datos ausentes como comodines. Mantener la comprobación definitiva de Core.

**Regresión necesaria:** manifiestos con listas vacías, campos ausentes, strings, ceros, negativos, decimales y entradas válidas; los inválidos deben rechazarse antes de descargar o ejecutar cualquier entrypoint.

### CORE-05 — `register()` puede informar éxito aunque la carga automática falle

**Prioridad: BAJA · VERIFICADO en fuente**

Cuando `M.booted` ya es true, `M.register` llama a `M.load(def.Id)` pero ignora su resultado y devuelve `true, def.Id`. Si `OnLoad` falla o el módulo no es compatible/autorizado, el registro puede reportarse como exitoso aunque el módulo no haya quedado activo.

El Universal Loader actual registra antes de `Core.Modules.boot()`, así que este caso no afecta al flujo inicial actual; sí puede confundir futuras cargas dinámicas.

**Corrección recomendada:** documentar claramente que register confirma solo el registro, o propagar un resultado separado de registro y activación. No cambiar el contrato sin revisar sus consumidores.

## Cobertura de pruebas

- **VERIFICADO por el usuario:** Hub integrado carga en Roblox/Delta sin errores de consola.
- **VERIFICADO por el usuario:** transición habitual Premium → Free probada y reportada como correcta.
- **No demostrado:** cada uno de los 12 escenarios enumerados en `CORE_STABILITY.md`; el documento contiene la matriz, pero no resultados individuales almacenados.
- **No encontrado en el árbol auditado:** suite automatizada dedicada al Core. Existe `Modules/Universal.bootstrap.test.lua`, que prueba el bootstrap del loader, no las carreras de carga/descarga del Core.
- Los escenarios concurrentes de este informe siguen pendientes de una prueba runtime controlada.

## Estado de rama y archivos protegidos

Al inicio de la auditoría:

- Rama `test/rcu-module-sync`: `5a774cbbc95b841bb8d217c31c5d2bcd22a35020`.
- Blob de `testhub.lua` en esa rama: `db43dca1ede0919bde5e96c73c0d1be9e594fe08`.
- Blob de `testhub.lua` en `main`: `cd853482d1adf801f05aae363967b6264c4d6615`.
- `Modules/RCU.module.lua`: `896bf076eb3d05e078d1653ac3f210d720e799ac`.
- `Modules/RCU.loader.lua`: `578738cc7a2ed8a33657ae30b31170748da55bb3`.

Esta auditoría no cambió esos archivos, no modificó `main`, no hizo merge, release ni despliegue.

## Orden recomendado de corrección

1. CORE-01 + CORE-02: generación/cancelación y revalidación de cargas pendientes.
2. CORE-03: serializar descarga y recarga.
3. LOADER-01: endurecer validación del manifiesto antes de ejecutar entrypoints.
4. CORE-04: aislar las definiciones/estado interno.
5. CORE-05: aclarar el contrato de registro dinámico.

Cada corrección debe ser pequeña, reversible y acompañada por una prueba aislada antes de integrarla al Hub.


## Validación posterior a las correcciones

- [x] Revisión estática de que el Core usa backing tables privadas y expone vistas de solo lectura.
- [x] Revisión estática de cancelación por generación y revalidación antes de activar.
- [x] Revisión estática del bloqueo de carga durante descarga/teardown y reintento encolado al volver a seleccionar.
- [x] Revisión estática de copia/congelación de definiciones y validación densa de IDs.
- [x] Revisión estática del validador universal y actualización del SHA fijado en el bootstrap.
- [x] Revisión de diff para confirmar que los cambios de código se limitan a `testhub.lua` y `Modules/Universal.loader.lua`.
- [ ] Compilación/ejecución Luau en el entorno Roblox/Delta.
- [ ] Pruebas concurrentes CORE-01/02/03.
- [ ] Pruebas de mutación de definición y de escritura sobre vistas públicas CORE-04.
- [ ] Pruebas negativas del manifiesto LOADER-01.
- [ ] Verificar el nuevo retorno de `register()` en un módulo que falle durante auto-carga CORE-05.

## Seguimiento de concurrencia — selección incompatible

Fecha: 2026-12-19

Durante la revisión posterior a la primera validación runtime se encontró un caso adicional:

- **CORE-06 — Una selección incompatible no invalida una carga suspendida.**
- Antes de la corrección, `M.select(id)` actualizaba `M.selected` y devolvía `"incompatible"`, pero no avanzaba la generación de solicitud. Una carga anterior que estuviera suspendida en `OnLoad` podía reanudarse y superar `loadIsCurrent`, porque esa comprobación valida generación, registro, compatibilidad y autorización, pero no la selección visible.
- **Corrección aplicada:** la rama incompatible llama ahora a `advanceRequest(nil)` antes de actualizar la selección. Esto cancela cualquier carga pendiente anterior sin descargar ni alterar módulos que ya estaban activos.
- **Commit:** `67f604cdf73994cc21794a311f276bca50c55efe`.
- **Validación estática:** el cambio se aplicó sobre un único bloque exacto de `M.select`; no se modificó el loader ni los módulos RCU.

### Regresión runtime pendiente

1. Registrar/usar dos módulos de prueba compatibles con la experiencia actual.
2. Hacer que el módulo A ceda ejecución dentro de `OnLoad`.
3. Mientras A está suspendido, seleccionar un módulo B incompatible.
4. Reanudar A.
5. Resultado esperado: A no debe pasar a `active`; debe ejecutar `OnUnload` y sus cleanups; la selección debe permanecer en B como incompatible.

La corrección está aplicada, pero este escenario todavía no se ha ejecutado en Delta.
