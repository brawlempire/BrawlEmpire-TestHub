# Universal Module Loader — implementación incremental

Rama: `test/rcu-module-sync`
Estado: **loader creado; integración en el arranque pendiente**.
No se modificó `main`, producción ni archivos grandes.

## Qué se implementó

Archivo nuevo: `Modules/Universal.loader.lua`
Commit que lo creó: `290bebcba032641a443e7b7ac4735034981586e6`

- Manifiesto central versionado dentro del loader (`MANIFEST`).
- Contrato por módulo: `Id`, `Name`, `Api`, `GameIds`, `PlaceIds`, `Entry`, `Commit`.
- Cada módulo se descarga desde un commit SHA de 40 caracteres; no usa ramas mutables.
- El loader filtra por `game.GameId` y `game.PlaceId` antes de descargar.
- Cada descarga, compilación y ejecución está aislada con `pcall`; un fallo no detiene el resto.
- Rechaza entradas inválidas y módulos que exijan una API superior.
- Evita registrar dos veces el mismo módulo durante la vida del hub.
- No ejecuta `Core.Modules.boot()`: el hub debe terminar el registro y después hacer boot.
- No reemplaza las comprobaciones de compatibilidad ni de tier de `Core.Modules`.

### Entrada registrada actualmente

- RCU: GameId `7178032757`, PlaceId `74260430392611`.
- Entry: `Modules/RCU.loader.lua`.
- Commit fijado: `68b937d11ed5cad335e2cd4fba557b8e09d69418`.
- El loader externo actual de RCU y el módulo RCU no fueron modificados.

Para añadir otro juego, se agrega una entrada al manifiesto con IDs confirmados, ruta y SHA inmutable de su entrypoint. No se añaden módulos de juegos desde esta tarea; Claude mantiene ese trabajo.

## Bloqueo de integración confirmado

El arranque actual de `testhub.lua` (aprox. línea 3033) todavía:
1. Inicializa `rcuModuleReady` usando el PlaceId de RCU.
2. Descarga `Modules/RCU.loader.lua` únicamente cuando el PlaceId es `74260430392611`.
3. Llama a `Core.Modules.boot()` después de esa espera.

Por eso el nuevo loader **todavía no se ejecuta en el cliente**. Para activarlo hay que reemplazar ese bootstrap específico por un único bootstrap universal, conservando la espera asíncrona y la llamada posterior a `Core.Modules.boot()`. No se hizo ese reemplazo porque `AGENTS.md` prohíbe reescribir `testhub.lua` (~288 KB) con la API de GitHub y todavía no hay un mecanismo de parche pequeño ya presente en el arranque. No declarar el sistema integrado hasta resolverlo.

## Contrato de integración requerido

1. Exponer `getgenv().BrawlEmpire` como ahora.
2. Iniciar `Modules/Universal.loader.lua` desde una URL raw fijada al commit que contiene el loader.
3. Ejecutarlo en tarea asíncrona y marcar el estado de carga al terminar, incluso si un módulo falla.
4. Esperar ese estado antes de `Core.Modules.boot()`, igual que hace hoy el gate del Key System.
5. Mantener `Core.Modules` como autoridad final para compatibilidad real, tier, carga, unload y rollback.
6. No cambiar Game Selector, UI, autenticación, LootLabs ni los módulos de juegos.

## Validación pendiente

- [x] Revisar el contrato real de registro de RCU: registra con `Core.Modules.register(definition)` y retorna `true`.
- [x] Verificar que el loader actual de RCU devuelve el resultado del módulo.
- [x] Crear el loader universal aislado y fijar el entrypoint RCU a SHA.
- [ ] Integrar el loader en el arranque sin reescribir `testhub.lua`.
- [ ] Ejecutar pruebas Luau/Delta: sin módulos, RCU compatible, PlaceId ajeno, URL rota, sintaxis rota y varios módulos.
- [ ] Confirmar que Premium/Free y selector conservan comportamiento actual.

## Restricciones

- Solo rama `test/rcu-module-sync`.
- No editar `Modules/RCU.module.lua` ni `Modules/RCU.loader.lua` mientras Claude trabaja en RCU.
- No tocar `main`, no desplegar, no publicar releases.
- No afirmar pruebas en Delta hasta que se ejecuten en el dispositivo.
