# RXRE 1.0.0 (Android) — captura de pantalla

## VERIFICADO (video y código, 2026-12-29)
- RXRE tiene `Settings → PRIVACY → Hide from recording` en su propia interfaz.
- Hub V2 mostraba "Unavailable": `recordingRow` en `Modules/UI/Panels.lua` era fijo, sin detectar el executor.
- Avisos de icono: graduation-cap, clipboard, circle, square, arrow_up, move (nombres usados en UntitledBoxing).

## INFORMADO POR LOS DEVS DE RXRE (no probado)
- Para ocultar un script en transmisión debe usar la librería Drawing y `.HideOnStream = true/false`.
- Se mencionó que el soporte de Android no está completo (sin precisar a qué función).

## INFERIDO
- Hub V2 usa interfaz de Roblox (ScreenGui), no Drawing: `HideOnStream` no la cubre.

## DESCONOCIDO
- Texto exacto que devuelven `identifyexecutor()` / `getexecutorname()` en RXRE.
- Si `HideOnStream` funciona en Android.
- Si el ajuste nativo de RXRE oculta una ScreenGui de Roblox.

## Cómo resolverlo
1. Ejecutar `Diagnostics/RXRE_Probe.lua` grabando la pantalla.
2. Activar el ajuste nativo de RXRE, abrir el Hub y grabar.

## Cargar la versión de prueba
`HubV2.rxre.lua` aplica cambios exactos sobre `HubV2.native.lua` del commit e02e34f (no lo reescribe).
