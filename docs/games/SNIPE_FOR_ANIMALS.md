# PERFIL DE JUEGO: Snipe For Animals (Disparo para animales)

- PlaceId: 134649509355224 (INFERIDO por el identificador de la ficha pública de Rolimon's; confirmar dentro del cliente con `game.PlaceId`).
- UniverseId: 10776692342 (INFERIDO por la ficha de RoStats; confirmar dentro del cliente con `game.GameId`).
- Versión del juego verificada: DESCONOCIDA. La ficha pública indicaba actualización reciente el 15 de diciembre de 2026.
- Executor / dispositivo: pendiente de prueba en Delta sobre Android (Infinix X670).
- Framework: DESCONOCIDO.
- Rutas clave (controllers, componentes UI, catálogos de datos): DESCONOCIDAS.
- Módulos del hub afectados: nuevo módulo `snipe-for-animals` (propuesto; aún no implementado).

## Resumen del juego

Snipe For Animals, de Marde Studios. El bucle principal descrito públicamente consiste en apuntar y capturar animales, colocarlos en un corral para generar ingresos, mejorar armas y alcance, entrenar en dianas y desbloquear zonas con animales más raros.

La experiencia es candidata prioritaria por su tracción reciente. Los contadores de terceros consultados el 17 de diciembre de 2026 mostraban aproximadamente 165K jugadores simultáneos en una medición y un promedio semanal cercano a 197K; el pico histórico reportado superaba 1.16M. Son estimaciones de terceros, no métricas oficiales de Roblox, y pueden variar.

## Hallazgos VERIFICADOS

- El usuario proporcionó un enlace Roblox `ExperienceDetails` cuyo código identifica la experiencia a resolver.
- Fuentes públicas de seguimiento identifican el título como **Snipe For Animals**, de **Marde Studios**, y describen el bucle de captura, corral, ingresos, mejoras de armas y entrenamiento.
- La ficha pública de Rolimon's usa el identificador `134649509355224`; RoStats usa `10776692342`. La asignación PlaceId/UniverseId indicada arriba sigue siendo INFERIDA hasta leer los valores dentro del juego.

## Hallazgos INFERIDOS

- Por los identificadores publicados, PlaceId probablemente es `134649509355224` y UniverseId probablemente es `10776692342`. Confirmar antes de registrar el módulo.
- La mecánica de disparo/captura parece ser el bucle de interacción central; no se conoce todavía si el cliente realiza la validación o si el servidor decide la captura.
- El juego parece combinar simulación/colección con una mecánica de apuntado. No asumir que una función de auto-aim, disparo o captura es posible ni segura sin inspeccionar la implementación real.

## Desconocidos / pendientes

1. Confirmar `game.PlaceId` y `game.GameId` desde Delta.
2. Registrar versión/build visible del juego y fecha de la sesión.
3. Identificar framework, controllers y módulos compartidos.
4. Localizar el flujo nativo de apuntar/disparar/capturar y la respuesta del servidor.
5. Inspeccionar catálogos de animales, rarezas, zonas, armas, dianas y datos del corral.
6. Probar primero lecturas de solo lectura; después, una acción mínima y reversible.
7. Definir funciones del módulo solo tras verificar la ruta nativa y sus efectos.

## Lo que NO funcionó (no repetir)

- No hay diagnósticos previos en este repositorio para esta experiencia.
- No usar IDs de fichas de terceros como prueba definitiva de PlaceId/UniverseId.
- No inventar nombres de controllers, remotes, argumentos ni rutas.

## Referencias públicas consultadas

- https://www.rolimons.com/game/134649509355224
- https://rostats.io/games/10776692342
- https://newgame.co.jp/metaverse/es/roblox/134649509355224/snipe-for-animals/guide/
