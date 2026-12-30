# RXRE 1.0.0 (Android) — captura de pantalla

## VERIFICADO (video y código, 2026-12-29)
- RXRE tiene `Settings → PRIVACY → Hide from recording` en su propia interfaz.
- Hub V2 mostraba "Unavailable": `recordingRow` en `Modules/UI/Panels.lua` era fijo, sin detectar el executor.
- Avisos de icono: graduation-cap, clipboard, circle, square, arrow_up, move (nombres usados en UntitledBoxing).

## VERIFICADO EN DISPOSITIVO (capturas, video y logs de `HubV2.rxre.lua`, 2026-12-29)
- `identifyexecutor()` devuelve `"RXRE", "1.0.0-android"`; `getexecutorname()` devuelve `"RXRE"`.
- Los grupos `privacy`, `icons` y `reload` se aplicaron y el Hub cargó.
- La fila muestra "Not covered" con la explicación sobre objetos Drawing.
- Los logs enviados no contienen avisos de icono no registrado.
- "Hide All HUD" oculta y permite reabrir el menú.
- `Drawing` existe; `HideOnStream = true` se escribe y se lee como `true` (esto NO prueba que oculte).

## INFORMADO POR LOS DEVS DE RXRE (no probado)
- Para ocultar un script en transmisión debe usar la librería Drawing y `.HideOnStream = true/false`.
- Se mencionó que el soporte de Android no está completo (sin precisar a qué función).

## INFERIDO
- Hub V2 usa interfaz de Roblox (ScreenGui), no Drawing: `HideOnStream` no la cubre.

## PENDIENTE
- Ver en una grabación si el texto A (`HideOnStream = true`) desaparece.
- Ver si el ajuste nativo de RXRE oculta una ScreenGui de Roblox.
- Confirmar el botón "Reload Interface" en esta versión.

## Cargar la versión de prueba
`HubV2.rxre.lua` aplica cambios exactos sobre `HubV2.native.lua` del commit e02e34f (no lo reescribe).
