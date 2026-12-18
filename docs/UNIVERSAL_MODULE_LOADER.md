# Universal Module Loader — implementación incremental

Rama: `test/rcu-module-sync`
Estado: **loader universal corregido; prueba de integración en memoria creada; testhub.lua principal aún intacto**.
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
- Evita registrar dos veces el mismo módulo en la misma instancia del Core. El caché queda vinculado al objeto Core y se invalida si cambia la instancia o versión del manifiesto.\n- Antes de marcar una entrada como cargada, comprueba que `Core.Modules.registry[entry.Id]` exista realmente. Si el módulo se desregistra, permite volver a cargarlo.
- No ejecuta `Core.Modules.boot()`: el hub debe terminar el registro y después hacer boot.
- No reemplaza las comprobaciones de compatibilidad ni de tier de `Core.Modules`.

### Entrada registrada actualmente

- RCU: GameId `7178032757`, PlaceId `74260430392611`.
- Entry: `Modules/RCU.loader.lua`.
- Commit fijado: `68b937d11ed5cad335e2cd4fba557b8e09d69418`.
- El loader externo actual de RCU y el módulo RCU no fueron modificados.

Para añadir otro juego, se agrega una entrada al manifiesto con IDs confirmados, ruta y SHA inmutable de su entrypoint. No se añaden módulos de juegos desde esta tarea; Claude mantiene ese trabajo.

## Prueba de integración aislada

Archivo: `Modules/Universal.bootstrap.test.lua`.

- Descarga `testhub.lua` desde el commit fijo `d62fc3e6c7cab766bb69a7614dbbaa1ca5b68dbc`.
- Verifica que el bloque antiguo de bootstrap exista exactamente una vez.
- Sustituye únicamente ese bloque en memoria por el bootstrap universal.
- Compila el hub completo con `loadstring` y lo ejecuta; no escribe ni reemplaza `testhub.lua`.
- Requiere una sesión limpia: no debe haber otra instancia de Brawl Empire ejecutándose.

Ejecución en Delta:
```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/brawlempire/BrawlEmpire-TestHub/test/rcu-module-sync/Modules/Universal.bootstrap.test.lua"))()
```

La prueba real en Delta sigue pendiente; la verificación estática del ancla y de los SHA sí se completó.

## Integración: parche exacto preparado

Se añadió `Modules/patches/Universal_bootstrap.diff` (commit `869c3989c6a40aa5177c929831a507716d6cf5a0`). Contiene únicamente el reemplazo del bloque final de bootstrap: cambia el gate `rcuModuleReady` por `modulesReady` y carga el Universal Loader fijado al commit `290bebcba032641a443e7b7ac4735034981586e6`. Mantiene `Core.Modules.boot()` después del registro, tanto en el flujo Free como en el callback del Key System.

**Este diff es un artefacto de parche, no un cambio aplicado al hub.**

## Bloqueo de integración confirmado

El arranque actual de `testhub.lua` (aprox. línea 3033) todavía:
1. Inicializa `rcuModuleReady` usando el PlaceId de RCU.
2. Descarga `Modules/RCU.loader.lua` únicamente cuando el PlaceId es `74260430392611`.
3. Llama a `Core.Modules.boot()` después de esa espera.

Por eso el nuevo loader **todavía no se ejecuta en el cliente**. Para activarlo hay que reemplazar ese bootstrap específico por un único bootstrap universal, conservando la espera asíncrona y la llamada posterior a `Core.Modules.boot()`. No se aplicó el reemplazo porque `AGENTS.md` prohíbe reescribir `testhub.lua` (~288 KB) con herramientas de GitHub. El archivo principal permanece intacto. La prueba aislada permite validar el bootstrap modificado sin reemplazar los 288 KB del hub; si pasa en Delta, el parche definitivo se aplicará por un mecanismo local/overlay permitido.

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
- [x] Preparar diff mínimo y verificable para el bloque de arranque.
- [ ] Aplicar el diff a `testhub.lua` mediante un mecanismo local/overlay permitido.
- [ ] Ejecutar pruebas Luau/Delta: sin módulos, RCU compatible, PlaceId ajeno, URL rota, sintaxis rota y varios módulos.
- [ ] Confirmar que Premium/Free y selector conservan comportamiento actual.

## Restricciones

- Solo rama `test/rcu-module-sync`.
- No editar `Modules/RCU.module.lua` ni `Modules/RCU.loader.lua` mientras Claude trabaja en RCU.
- No tocar `main`, no desplegar, no publicar releases.
- No afirmar pruebas en Delta hasta que se ejecuten en el dispositivo.
