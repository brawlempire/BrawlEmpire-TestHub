# METODOLOGÍA UNIVERSAL DE INGENIERÍA INVERSA DIRIGIDA (Roblox)

Sirve para cualquier juego y para cualquier asistente de IA (Claude, ChatGPT, otros).
Uso: pegar este archivo + el perfil del juego (docs/games/<JUEGO>.md) al empezar un chat nuevo.
La IA no recuerda chats anteriores: todo lo importante debe estar en estos archivos.

## Instrucción para la IA
Sigue este método en orden. No propongas soluciones basadas en suposiciones. Si te falta un dato,
investiga exactamente ese dato; no repitas toda la auditoría. Pide primero el perfil del juego si no está.

## Principios
1. Reutilizar la lógica nativa del juego (callbacks, controllers, funciones). No simular clics, no reconstruir a ciegas.
2. Cada afirmación lleva etiqueta: VERIFICADO (probado en el juego), INFERIDO (deducido de evidencia) o DESCONOCIDO.
3. Cada diagnóstico responde UNA pregunta concreta. Nada de diagnósticos genéricos ni volcados enormes.
4. Solo lectura hasta identificar la ruta nativa. Una función solo se invoca si la evidencia muestra que es la nativa,
   sin argumentos inventados y avisando del efecto. Las pruebas con efecto se hacen con cuenta secundaria.
5. Un `true` o un `pcall` exitoso no es éxito: verificar siempre el estado real (posición, dato, UI).
6. Alcance: automatizar acciones de la propia cuenta con la lógica del cliente. Fuera de alcance: duplicar objetos o
   monedas, saltarse validaciones del servidor, spam de remotes, perjudicar a otros jugadores.
7. El cliente solo controla lo que el servidor deja. Si una acción depende de validación del servidor,
   decirlo y no prometer lo imposible.

## Flujo
### Fase 0: perfil del juego
Rellenar docs/games/_TEMPLATE.md: PlaceId, UniverseId, versión, framework, rutas, hallazgos previos.
Los juegos se actualizan: anotar la versión y volver a verificar si cambia.

### Fase 1: capacidades del executor (una sola vez por executor)
Probar con funciones propias, no del juego: getconstants, getupvalues, getproto, getprotos, getgc/filtergc, decompile,
getscriptbytecode, getconnections, writefile, setclipboard.
Comprobar qué DEVUELVE cada una (tipos). Lecciones ya confirmadas:
- `debug.getproto(f, i, true)` devuelve una TABLA de closures vivos con upvalues; sin `true` devuelve un proto sin upvalues.
- `decompile` suele fallar con scripts del juego ("failed to get script bytecode"), aunque `getscriptbytecode` funcione.
- Los índices de constantes/upvalues pueden tener huecos: leer con pairs, no ipairs.
- Si una API devuelve un tipo inesperado, el diagnóstico debe mostrarlo, no descartarlo en silencio.

### Fase 2: localizar
1. ¿Qué hace el jugador a mano para disparar la función? (botón, menú, prompt, tecla)
2. Dónde vive: PlayerScripts (Controllers, Components, UI), ReplicatedStorage (Shared, Packages, List/Data), PlayerGui.
3. Identificar el framework (Knit, módulos propios, remotes sueltos) y cómo se obtienen los controllers.
4. Buscar por constantes/strings con getgc/filtergc o recorriendo módulos con require.
5. Para botones de UI: getconnections sobre sus señales muestra el callback real conectado.

### Fase 3: inspeccionar (solo lectura)
1. Jerarquía de protos (getprotos) y closures vivos (getproto con true).
2. Constantes y upvalues de cada uno. Lo clave suele ser QUÉ DATOS CAPTURA cada closure
   (IDs, definiciones, tablas de datos, controllers).
3. Contar closures vivos: si hay menos que entradas en el catálogo, probablemente solo existen los desbloqueados (INFERIDO).
4. Si decompile falla: exportar bytecode con getscriptbytecode + writefile (base64) para desensamblar fuera.
5. Datos de entrada: localizar los catálogos reales (listas de huevos, mapas, ítems) y cómo se relacionan por ID.
   No asumir que el nombre visible es el ID interno.

### Fase 4: prueba mínima aislada
- Script corto, separado del hub, que localiza el callback por una clave inequívoca (ID capturado en upvalue) y lo invoca.
- Verificar el resultado real y reportar el valor medido (p. ej. distancia, cambio de dato), no solo `ok true`.
- Probar en más de una situación (desde distintos puntos de partida, con y sin menú abierto).

### Fase 5: integrar
- Cambios pequeños y reversibles, solo en la rama de pruebas. Nunca main ni releases sin permiso explícito.
- Casos negativos con mensaje claro y sin acción: callback inexistente, recurso bloqueado, selección inválida.
- Sin respaldos que simulen clics cuando ya existe la ruta nativa.
- No tocar lo que ya funciona sin razón demostrada.

### Fase 6: documentar
Añadir al perfil del juego: descubrimiento, evidencia, prueba y resultado. Registrar también lo que NO funcionó para no repetirlo.

## Formato de entrega por módulo
A. Descubrimiento · B. Evidencia · C. Prueba realizada · D. Resultado (qué funcionó, qué falló, qué falta) ·
E. Archivos a modificar · F. Validación pendiente.

## Reglas de repositorio y entorno
- Entorno actual: Delta en Android; evitar herramientas que requieran PC.
- Rama de pruebas únicamente; cambios incrementales; conservar el diseño del hub.
- Los archivos muy grandes no se pueden reescribir con seguridad por herramientas de GitHub: dividir en módulos pequeños.
- Si un loader fija un SHA de commit, actualizarlo tras cada cambio o apuntar a la rama de pruebas.
- Salida de diagnósticos compacta: copiable desde el móvil y/o guardada con writefile.

## Prompt corto para pegar en un chat nuevo
"Sigue la metodología de docs/METHODOLOGY.md (ingeniería inversa dirigida, evidencia etiquetada, solo lectura
hasta localizar el callback nativo, prueba mínima y luego integración). Aquí está el perfil del juego: <pegar>.
Objetivo: <función>. No inventes argumentos ni repitas auditorías genéricas."
