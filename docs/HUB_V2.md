# Hub V2 (interfaz nueva) — solo rama de pruebas

## Cómo probar
```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/brawlempire/BrawlEmpire-TestHub/test/rcu-module-sync/HubV2.lua"))()
```

## Cómo funciona
- `testhub.lua` NO se modifica. `HubV2.lua` descarga la versión fijada (c100df5), inserta en memoria 5 ediciones con ancla
  única (estado de toggles/sliders, `Auth.expiry`, puente a la UI) y carga `Modules/UI/*.lua` (fijados a e62a2d0).
- Si un ancla o una descarga falla, carga el hub actual sin cambios y avisa en consola.
- Si `testhub.lua` cambia, hay que actualizar `HUB_COMMIT` en `HubV2.lua`. Si cambian los módulos de UI, `UI_COMMIT`.

## VERIFICADO (solo en simulación, no en Roblox)
- Entorno: Lua 5.4 con una API de Roblox simulada; el hub y `RCU.module.lua` reales.
- Arranque, Key System (versión Free), navegación, idiomas en/es, temas, ajustes y recarga sin errores del hub.
- Con Premium simulado, RCU carga y sus 3 paneles de detalle abren y devuelven las filas a su sitio.
- RCU aparece como `locked` en Free: para verlo en la barra lateral hace falta una key Premium.
- Máximos por función (compilador Lua 5.4, orientativo para Luau): hub parcheado 167 locales / 38 upvalues (igual que el
  original); módulos nuevos 60 locales / 26 upvalues.

## DESCONOCIDO / PENDIENTE (probar en Delta Android)
1. El loadstring carga sin avisos `Hub V2 not applied` / `failed to install` en consola.
2. Key System: aspecto, key válida, inválida y caducada, "Remember" al volver a entrar.
3. Barra lateral y subpestañas sin texto cortado; modo diestro y botones compactos.
4. Botón de 3 barras en RCU Minions / RCU Market: abrir, usar los controles, Volver e Inicio.
5. Ajustes: escalas, opacidad, desenfoque, tocar fuera del menú (joystick), ocultar/mantener HUD.
6. Minimizar, arrastrar la cápsula, restaurar y cerrar.

## Límites conocidos
- Paneles de detalle: solo los grupos declarados en `Modules/UI/Shell.lua` (`GROUPS`). RCU no usa interruptores, así que
  arriba a la derecha va su botón de acción; "Restablecer" solo aparece si hay un valor restablecible.
- La barra "Preset activo" está soportada pero ningún módulo define presets.
- Algunas animaciones con `TweenService` directo (carga del selector, escala de ventanas) no respetan "Animaciones".
- La ventana del Key System sigue la escala del menú, no la de ventanas.

## Ajustes nuevos
`OverlayScale`, `PopupScale`, `MenuAuto`, `OverlayAuto`, `PopupAuto`, `HudStyle`, `CompactButtons`, `RightHanded`,
`ListView`, `TouchOutside`, `KeepHUD`, `Animations`, `MenuOpacity`, `BackgroundBlur`, `NotifyOpacity`,
`NotifyClickThrough`, `HideHUD`. La escala del menú reutiliza `UIScale`.
