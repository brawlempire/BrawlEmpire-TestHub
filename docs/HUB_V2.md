# Hub V2 (interfaz nueva) — solo rama de pruebas

## Cómo probar
```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/brawlempire/BrawlEmpire-TestHub/test/rcu-module-sync/HubV2.lua"))()
```

## Cómo funciona
- `testhub.lua` NO se modifica. `HubV2.lua` descarga la versión fijada (c100df5), inserta en memoria ediciones con ancla
  única (toggles/sliders, `Auth.expiry`, selector de juegos, fila de Home y puente a la UI) y carga
  `Modules/UI/Shell.lua`, `Polish.lua` y `Panels.lua` (fijados a 74aee9c).
- Si un ancla o una descarga falla, carga el hub actual sin cambios y avisa en consola.
- Si `testhub.lua` cambia, hay que actualizar `HUB_COMMIT` en `HubV2.lua`. Si cambian los módulos de UI, `UI_COMMIT`.
- `HubV2.native.lua` lo genera `tools/build_hubv2.py` (GitHub Actions) con su propio pin `UI`; no editarlo a mano.
  `HubV2.lua` queda como respaldo con la UI anterior.

## Privacidad (solo en `HubV2.native.lua`)
- **Hide All HUD**: al activarlo se minimiza el menú, la cápsula se resalta ~1,5 s y queda invisible. La zona táctil es
  el propio botón de abrir de la cápsula, ampliado a todo su tamaño; el botón de cerrar queda oculto. Toasts ocultos,
  módulos en marcha. Se desactiva desde Settings.
  VERIFICADO en Delta Android (prueba del usuario, 2026-12-22): ocultar y reabrir tocando la zona invisible.
  DESCONOCIDO: desactivar el ajuste y recargar con el ajuste guardado.
- **Hide from recording**: NO DISPONIBLE. Excluir la interfaz de capturas/grabaciones en Android requiere
  `FLAG_SECURE` desde código nativo de la app. No se conoce ninguna función de Luau ni de Delta que lo haga, así que la
  fila aparece deshabilitada y no se simula. Si un ejecutor documenta una API real, integrarla y probarla antes.

## Pulido (Polish.lua)
- Temas quitados del Hub V2: Rakuzan, Black Hole, Chinese Ninja, Cyberpunk, Black & Red. Si estaba guardado uno de
  ellos, pasa a Wine Red. El hub original (`testhub.lua`) los conserva.
- Selector de juegos: tarjeta compacta con botón LOAD propio, que usa la misma función de carga que antes.
- Home: fila de juego más alta, nombre en dos líneas y sin número de versión.

## VERIFICADO (solo en simulación, no en Roblox)
- Entorno: Lua 5.4 con una API de Roblox simulada; el hub y `RCU.module.lua` reales.
- Arranque, Key System (versión Free), navegación, idiomas en/es, temas, ajustes, selector y recarga sin errores del hub.
- Con Premium simulado, RCU carga, LOAD cierra el selector y los 3 paneles de detalle abren y devuelven las filas.
- RCU aparece como `locked` en Free: para verlo en la barra lateral hace falta una key Premium.
- Ninguna clave `en`/`es` sin pareja.
- Máximos por función (compilador Lua 5.4, orientativo para Luau): hub parcheado 169 locales / 40 upvalues
  (original 167 / 38); módulos nuevos 60 locales / 26 upvalues.

## DESCONOCIDO / PENDIENTE (probar en Delta Android)
1. El loadstring carga sin avisos `Hub V2 not applied` / `failed to install` en consola.
2. Key System: aspecto, key válida, inválida y caducada, "Remember" al volver a entrar.
3. Selector de juegos: sin textos encimados, miniatura, contador de jugadores y botón LOAD.
4. Barra lateral y subpestañas sin texto cortado; modo diestro y botones compactos.
5. Botón de 3 barras en RCU Minions / RCU Market: abrir, usar los controles, Volver e Inicio.
6. Ajustes: escalas, opacidad, desenfoque, tocar fuera del menú (joystick), ocultar/mantener HUD.
7. Minimizar, arrastrar la cápsula, restaurar y cerrar.

## Límites conocidos
- Paneles de detalle: solo los grupos declarados en `Modules/UI/Shell.lua` (`GROUPS`). RCU no usa interruptores, así que
  arriba a la derecha va su botón de acción; "Restablecer" solo aparece si hay un valor restablecible.
- La barra "Preset activo" está soportada pero ningún módulo define presets.
- Algunas animaciones con `TweenService` directo (carga del selector, escala de ventanas) no respetan "Animaciones".
- La ventana del Key System sigue la escala del menú, no la de ventanas.
- El selector en vertical (pantalla estrecha) puede cortar el nombre del juego.

## Ajustes nuevos
`OverlayScale`, `PopupScale`, `MenuAuto`, `OverlayAuto`, `PopupAuto`, `HudStyle`, `CompactButtons`, `RightHanded`,
`ListView`, `TouchOutside`, `KeepHUD`, `Animations`, `MenuOpacity`, `BackgroundBlur`, `NotifyOpacity`,
`NotifyClickThrough`, `HideHUD`. La escala del menú reutiliza `UIScale`.
