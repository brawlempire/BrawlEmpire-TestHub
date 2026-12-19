# Universal Module Loader — integración en test branch

Branch: `test/rcu-module-sync`
Estado: **integrado en `testhub.lua`; loader fijado por commit SHA; RCU y Untitled Boxing Game están registrados en el manifiesto.**
No se modificó `main` ni los archivos de implementación de RCU.

## Loader universal

Archivo: `Modules/Universal.loader.lua`
Commit fijado desde el bootstrap del Hub: `8663bf4038b6ac964899709cad6be4ecc9b6bf3a`
Blob del loader endurecido: `f9e75df233597d39f86b917b2442d8659b350533`.

Contrato por módulo: `Id`, `Name`, `Api`, `GameIds`, `PlaceIds`, `Entry`, `Commit`.

- El manifiesto se versiona dentro del loader.
- Cada entrypoint de juego se descarga desde un SHA de 40 caracteres, no desde una rama mutable.
- El loader filtra por GameId/PlaceId antes de descargar.
- Descarga, compilación y registro se aíslan con `pcall`.
- Verifica que el módulo haya registrado el Id declarado.
- No ejecuta `Core.Modules.boot()`; el bootstrap del Hub lo hace después de terminar el registro.
- `Core.Modules` conserva la autoridad final sobre compatibilidad real, tier, carga y descarga.

### Entrada actual

- RCU: GameId `7178032757`, PlaceId `74260430392611`.
- Entry: `Modules/RCU.loader.lua`.
- Commit del entrypoint fijado en el manifiesto: `b95d9af1490ffe5acf23bc21374b277c11288ced`.
- No se modificaron `Modules/RCU.module.lua` ni `Modules/RCU.loader.lua` en esta integración.

## Integración en el Hub

`testhub.lua` contiene el bloque `UNIVERSAL MODULE LOADER (TEST)` cerca de la línea 3065.

- Descarga `Modules/Universal.loader.lua` desde el commit fijo `8663bf4038b6ac964899709cad6be4ecc9b6bf3a`.
- Compila y ejecuta el loader en una tarea asíncrona.
- Espera `modulesReady` antes de ejecutar `Core.Modules.boot()`.
- Si falla la descarga/compilación/registro, informa el error y libera la espera para que Free no quede bloqueado.
- El gate del Key System y el flujo sin Key System llaman al mismo `bootModulesWhenReady()`.

## Prueba aislada de bootstrap

Archivo: `Modules/Universal.bootstrap.test.lua`.

- Descarga un snapshot de `testhub.lua` fijado al commit `d62fc3e6c7cab766bb69a7614dbbaa1ca5b68dbc`.
- Comprueba que el bloque antiguo de bootstrap aparezca exactamente una vez.
- Sustituye solo ese bloque en memoria por el bootstrap universal.
- Compila y ejecuta el Hub sin escribir el archivo principal.
- Requiere una sesión limpia, sin otra instancia del Hub.

El usuario confirmó que la prueba aislada cargó correctamente en Delta. La integración posterior del loader universal también está presente en la rama de pruebas; el usuario confirmó después que el Hub integrado carga y funciona.

## Estado de validación

- [x] Loader universal versionado y fijado por SHA.
- [x] Manifiesto RCU con GameId, PlaceId, ruta y commit inmutable.
- [x] Bootstrap universal integrado en `testhub.lua`.
- [x] Registro de módulos termina antes de `Core.Modules.boot()`.
- [x] Prueba aislada de bootstrap ejecutada por el usuario con carga correcta.
- [x] Hub integrado probado por el usuario en Roblox/Delta.
- [ ] Pruebas negativas específicas: URL rota, respuesta vacía, sintaxis inválida, entrypoint que no registra el Id declarado.
- [ ] Pruebas con varios módulos registrados y experiencias no compatibles.
- [ ] Añadir nuevos juegos solo cuando sus IDs y entrypoints estén confirmados; Claude mantiene los módulos específicos.

## Restricciones

- Solo rama `test/rcu-module-sync`.
- No modificar `main`, no desplegar ni publicar releases.
- No editar `Modules/RCU.module.lua` ni `Modules/RCU.loader.lua` mientras Claude trabaja en RCU.
- No añadir juegos con IDs inferidos.
- Linkvertise permanece aplazado.


## Manifest validation hardening — 2026-12-18

El loader ahora rechaza listas de IDs ausentes/vacías, dispersas, con tipos incorrectos o valores que no sean enteros positivos. La coincidencia GameId/PlaceId usa la misma política OR del Core y los entrypoints con rutas que contienen `..` se rechazan. El bootstrap del Hub quedó actualizado al SHA nuevo del loader.

Estas reglas están verificadas por inspección estática; las pruebas negativas del manifiesto siguen pendientes en runtime.

## Untitled Boxing Game — V0.1 integration

- GameId (UniverseId): `4730278139`.
- PlaceId: `13621938427`.
- Module: `Modules/UntitledBoxing.module.lua` (`untitled-boxing-game`).
- Entrypoint: `Modules/UntitledBoxing.loader.lua`.
- Entrypoint commit pinned in the manifest: `e6aaf44b9706a26d0c9812d7c1518c81360a100c`.
- Module source commit pinned by the entrypoint: `d7df82446de4769272a81b5c4579a4bdd940248f`.
- Universal loader commit pinned by `testhub.lua`: `0324716edadd60b4846b4a6a9e7f8571a8c94f39`.

V0.1 provides a Home page, PC/mobile control reference, manual Combat Lab reaction drills for M1/M2-Uppercut/Ultimate/Feint/Dash scenarios, a style study notebook, manual Ranked result tracking, and settings persisted through Core module settings. It does not inspect opponents or automate live PvP inputs (dodge, block, counter, punch).

The selector remains generic: the manifest entry registers only when the real `game.GameId` or `game.PlaceId` matches UBG. Core.Modules independently rechecks compatibility before loading.
