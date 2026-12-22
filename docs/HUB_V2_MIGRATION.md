# Hub V2: auditoría de dependencias y plan de migración

Base: `testhub.lua` (3253 líneas, igual en `c100df5` y `a275660`). Auditoría inicial por lectura y búsqueda, no en Roblox.

## Secciones del hub original
| Bloque | Líneas aprox. | Depende de |
|---|---|---|
| Servicios, Config, fuentes, iconos | 1-126 | executor: writefile, getcustomasset |
| Temas y Settings | 127-187 | Config, readfile/writefile |
| Localización | 188-457 | Settings |
| Utilidades, GUI, sonidos, arrastre | 458-673 | C, F, Loc |
| Ventana, avisos, modales, temas, componentes, pestañas, Home | 674-1260 | todo lo anterior |
| Universal Core | 1261-1787 | Settings, Loc, iconos, pestañas |
| Selector de juegos | 1788-2221 | Core.Modules, presencia (HTTP) |
| Modal de idioma | 2232-2301 | Core.Modal |
| Key System | 2302-3174 | Core.Auth, backend HTTP |
| Stats y arranque de módulos | 3175-final | Core.Modules |

## Dependencias en tiempo de ejecución
- `HubV2.lua` descarga `testhub.lua` (c100df5) y Shell, Polish y Panels (74aee9c).
- El hub descarga `Modules/Universal.loader.lua` (79ebb44), que carga `RCU.loader.lua` y `UntitledBoxing.loader.lua`.
- `RCU.loader.lua` aplica ediciones sobre `RCU.module.lua`.
- `Config.KeySystem.Url` apunta al Worker de TEST. Cambiarlo para la versión oficial requiere permiso explícito.

## Orden de migración
1. Copiar el hub completo dentro de `HubV2.lua` (o módulos) e integrar de forma nativa las 19 ediciones ancladas. Sin cambios de comportamiento.
2. Integrar Shell, Panels y Polish sin el puente.
3. Separar módulos de menor a mayor riesgo: iconos, localización, temas, UI, selector, Core y por último Key System.
4. Tras cada etapa: compilar con Luau, revisar pares en/es, simular y probar en Delta.

Durante todo el proceso `testhub.lua` queda intacto como respaldo.

## Pendiente de decidir
- `HubV2.lua` único o varios módulos fijados por commit (más archivos implica más descargas que pueden fallar).
