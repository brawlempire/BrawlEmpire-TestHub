# Universal Module Loader — diseño y auditoría

Estado: diseño previo a implementación. Rama objetivo: `test/rcu-module-sync`.

## Objetivo

Eliminar la carga externa específica de RCU por PlaceId y permitir que el hub descubra y registre módulos de distintos juegos mediante un único bootstrap, sin rehacer `Core.Modules`, cambiar el diseño del hub ni debilitar las comprobaciones reales de GameId/PlaceId.

## Auditoría del estado actual

### Core.Modules — VERIFICADO

- `Core.API = 1`; `Core.Modules` contiene `registry`, `order`, `active`, `state` y `booted`.
- `register(def)` valida esquema, identificador, versión, tier, API, GameIds/PlaceIds, pestañas, defaults y callbacks.
- `load(id)` vuelve a comparar `game.GameId` y `game.PlaceId` reales antes de ejecutar `OnLoad`; también valida el tier.
- `resolve()` mantiene un solo módulo activo para la experiencia actual.
- `unload()` ejecuta `OnUnload` y destruye conexiones, cleanups y pestañas.
- El Game Selector consulta `Core.Modules`; no debe convertirse en autoridad de compatibilidad.
- `ctx.connect` y `ctx.onUnload` ya ofrecen ciclo de vida para módulos.

### Bootstrap externo actual — VERIFICADO

- `testhub.lua` espera el registro del módulo RCU antes de ejecutar `Core.Modules.boot()`, para evitar una carrera con la restauración rápida de Premium.
- El bootstrap solo se ejecuta si `game.PlaceId == 74260430392611`.
- Descarga `Modules/RCU.loader.lua` desde una URL raw fijada a un commit SHA.
- `RCU.loader.lua` descarga una versión base de `Modules/RCU.module.lua` fijada por SHA, aplica un overlay de anclas exactas y luego compila/ejecuta el módulo.
- `RCU.module.lua` obtiene `getgenv().BrawlEmpire`, exige Core API 1 y tiene una comprobación temprana de PlaceId que impide que se registre en otros juegos.
- Por tanto, la ruta de carga externa sí es específica de RCU aunque el Core ya tenga un registro de módulos genérico.

## Contrato propuesto

1. **Un único bootstrap universal**: se ejecuta después de exponer `getgenv().BrawlEmpire`, no depende del PlaceId de un juego concreto.
2. **Manifiesto central**: cada entrada declara `Id`, `Name`, `Version`, `GameIds`, `PlaceIds`, `Entry`, `Commit` y `Api`. No incluir secretos.
3. **Fuentes inmutables**: cada entry apunta a un archivo raw de un commit SHA, no a `main` ni a una rama mutable. El manifiesto/bootstrap también debe tener una estrategia de versión reproducible.
4. **Registro antes del boot**: el bootstrap carga y registra las definiciones disponibles; solo después llama a `Core.Modules.boot()`. Evitar que cada módulo llame a `boot()` por su cuenta.
5. **Core como autoridad**: el manifiesto sirve para descubrir/descargar; `Core.Modules.load()` sigue siendo quien valida los IDs reales y el tier.
6. **Módulos seguros al evaluar**: el archivo de un módulo puede declarar funciones y registrar su definición en cualquier experiencia; la lógica específica del juego vive dentro de `OnLoad`/builders y no se ejecuta hasta que Core confirma compatibilidad.
7. **Sin fallbacks cruzados**: un módulo con descarga, compilación o registro fallido queda en estado de error/log; nunca ejecutar otro módulo para “rellenar”.
8. **Aislamiento de fallos**: un módulo roto no debe impedir registrar los demás. Reportar Id, etapa y error sin exponer tokens ni datos sensibles.
9. **Compatibilidad de API**: rechazar manifiestos/módulos que exijan un Core API superior.
10. **Caché y rollback**: posponer hasta tener una estrategia verificable y compatible con el executor; no añadir caché opaca en la primera versión.

## Cambio necesario en RCU

- Retirar la comprobación temprana de PlaceId que hace que RCU no se registre fuera de su juego.
- Conservar `PlaceIds = { 74260430392611 }` en la definición del módulo. La validación real queda en `Core.Modules`.
- Mantener la técnica de overlay nativo de teleport hasta que Claude la integre y valide en el archivo base; no mezclar esa tarea con la refactorización del bootstrap.

## Restricción de implementación

`AGENTS.md` indica que `testhub.lua` (~288 KB) y `Modules/RCU.module.lua` (~190 KB) no deben reescribirse completos mediante herramientas de GitHub. La primera implementación debe encontrar una ruta de parche pequeño/reversible para cambiar el bootstrap de `testhub.lua`; no se debe hacer un reemplazo completo improvisado. Si no existe una vía segura, documentar el bloqueo antes de editar.

## Pruebas de aceptación

- El hub arranca normalmente aunque no haya módulos disponibles.
- RCU se registra y carga solo en su PlaceId real.
- Un módulo de otro juego se registra en el catálogo, pero no carga ni ejecuta funciones fuera de sus IDs.
- Un módulo con API superior, URL inválida o sintaxis rota falla de forma aislada y legible.
- Solo un módulo queda activo a la vez.
- Cambiar de selección nunca altera la comprobación de GameId/PlaceId reales.
- Descargar un módulo elimina sus conexiones, cleanups y pestañas.
- Premium/Free conserva exactamente las reglas actuales.
- Sin cambios de UI, sin tocar `main`, sin despliegues.

## Orden de implementación

1. Finalizar RCU en su rama actual con Claude y estabilizar su contrato de registro.
2. Resolver una técnica de parche pequeño para el bootstrap de `testhub.lua`.
3. Crear el manifiesto y el bootstrap universal en archivos nuevos.
4. Adaptar RCU para registro global y compatibilidad gestionada por Core.
5. Añadir el perfil y módulo de Snipe For Animals después de confirmar IDs desde el cliente.
6. Pruebas Delta en Android, primero RCU y luego Snipe For Animals.
