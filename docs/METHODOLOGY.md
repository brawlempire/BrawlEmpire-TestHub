# METODOLOGÍA UNIVERSAL DE INGENIERÍA INVERSA DIRIGIDA (Roblox) — OBLIGATORIA

Sirve para cualquier juego y cualquier asistente de IA o desarrollador.
La IA no recuerda chats anteriores: todo lo importante debe estar en el repo (este archivo + `docs/games/<JUEGO>.md`).

## REGLA OBLIGATORIA
Esta metodología es la referencia obligatoria para cualquier investigación, diagnóstico, implementación o modificación.
Al comenzar un módulo nuevo:
1. Lee este archivo.
2. Lee el perfil del juego en `docs/games/` (si no existe, créalo desde `_TEMPLATE.md` primero).
3. Revisa los hallazgos previos y la lista de "NO FUNCIONÓ".
4. No repitas diagnósticos ya resueltos; investiga solo el dato que falta.
5. Documenta los hallazgos nuevos en el perfil, con etiqueta de certeza, en el mismo cambio.
6. Si la metodología cambia, actualiza este archivo y mantén coherente el perfil.

Si empiezas a proponer soluciones basadas en suposiciones sin haber investigado la implementación real, detente y vuelve aquí.

## Principios
1. Reutilizar la lógica nativa del juego (callbacks, controllers, funciones). No simular clics ni reconstruir a ciegas.
2. Cada afirmación lleva etiqueta: VERIFICADO (probado en el juego), INFERIDO (deducido de evidencia) o DESCONOCIDO. No presentes hipótesis como descubrimientos.
3. Cada diagnóstico responde UNA pregunta concreta. Nada de diagnósticos genéricos ni volçados enormes.
4. Solo lectura hasta identificar la ruta nativa. Una función solo se invoca si la evidencia muestra que es la nativa,
   sin argumentos inventados y avisando del efecto. Las pruebas con efecto se hacen con cuenta secundaria.
5. Un `true` o un `pcall` exitoso no es éxito: verificar siempre el estado real (posición, dato, UI).
6. Alcance: automatizar acciones de la propia cuenta con la lógica del cliente. Fuera de alcance: duplicar objetos o
   monedas, saltarse validaciones del servidor, spam de remotes, perjudicar a otros jugadores, y evadir sistemas de
   detección de anticheat (esta metodología no cubre eso). Usar executors implica riesgo de baneo.
7. El cliente solo controla lo que el servidor deja. Si una acción depende de validación del servidor, decirlo.

## Flujo
### Fase 0: perfil del juego
Rellenar `docs/games/_TEMPLATE.md`: PlaceId, UniverseId, versión, framework, rutas, hallazgos previos.
Los juegos se actualizan: anotar la versión y volver a verificar si cambia.

### Fase 1: capacidades del executor (una vez por executor)
Probar con funciones propias, no del juego: getconstants, getupvalues, getproto, getprotos, getgc/filtergc, decompile,
getscriptbytecode, getconnections, writefile, setclipboard. Comprobar qué DEVUELVE cada una (tipos). Confirmado:
- `debug.getproto(f, i, true)` devuelve una TABLA de closures vivos con upvalues; sin `true` devuelve un proto sin upvalues.
- `decompile` suele fallar con scripts del juego ("failed to get script bytecode"), aunque `getscriptbytecode` funcione.
- Los índices de constantes/upvalues pueden tener huecos: leer con pairs, no ipairs.
- Si una API devuelve un tipo inesperado, el diagnóstico debe mostrarlo, no descartarlo en silencio.

### Fase 2: localizar
1. ¿Qué hace el jugador a mano para disparar la función? (botón, menú, prompt, tecla)
2. Dónde vive: PlayerScripts (Controllers, Components, UI), ReplicatedStorage (Shared, Packages, List/Data), PlayerGui.
3. Identificar el framework (Knit, módulos propios, remotes sueltos) y cómo se obtienen los controllers.
4. Buscar por constantes/strings con getgc/filtergc o recorriendo módulos con require.
5. Para botones de UI: getconnections sobre sus señales muestra el callback conectado (puede ser un componente propio).

### Fase 3: inspeccionar (solo lectura)
1. Jerarquía de protos (getprotos) y closures vivos (getproto con true).
2. Constantes y upvalues de cada uno. Lo clave suele ser QUÉ DATOS CAPTURA cada closure (IDs, definiciones, controllers).
3. Contar closures vivos: si hay menos que entradas en el catálogo, probablemente solo existen los desbloqueados (INFERIDO).
4. Si decompile falla: exportar bytecode con getscriptbytecode + writefile (base64) para desensamblar fuera.
5. Localizar los catálogos reales (huevos, mapas, ítems) y cómo se relacionan por ID. No asumir que el nombre visible es el ID.

### Fase 4: prueba mínima aislada
- Script corto, separado del hub, que localiza el callback por una clave inequívoca (ID capturado en upvalue) y lo invoca.
- Verificar el resultado real y reportar el valor medido (distancia, cambio de dato), no solo `ok true`.
- Probar en más de una situación (distintos puntos de partida, con y sin menú abierto). Una sola prueba no generaliza.

### Fase 5: integrar
- Cambios pequeños y reversibles, solo en la rama de pruebas. Nunca main ni releases sin permiso explícito.
- Casos negativos con mensaje claro y sin acción: callback inexistente, recurso bloqueado, selección inválida.
- Sin respaldos que simulen clics cuando ya existe la ruta nativa. Sin elegir otro callback como respaldo.
- Umbrales medidos con una sola prueba se marcan PROVISIONALES en el código y en el perfil.
- No tocar lo que ya funciona sin razón demostrada.

### Fase 6: documentar
Añadir al perfil: descubrimiento, evidencia, prueba y resultado. Registrar también lo que NO funcionó.

## Formato de entrega por módulo
A. Descubrimiento · B. Evidencia · C. Prueba realizada · D. Resultado (qué funcionó, qué falló, qué falta) ·
E. Archivos a modificar · F. Validación pendiente.

## Reglas de repositorio y entorno
- Entorno actual: Delta en Android; evitar herramientas que requieran PC.
- Rama de pruebas únicamente; cambios incrementales; conservar el diseño del hub.
- Los archivos muy grandes no se pueden reescribir con seguridad con herramientas de GitHub (solo admiten reemplazo completo):
  usar parches/overlays pequeños verificados o dividir en módulos pequeños.
- Si un loader fija un SHA de commit, actualizarlo tras cada cambio o apuntar a la rama de pruebas.
- Salida de diagnósticos compacta: copiable desde el móvil y/o guardada con writefile.

## Anexo A: acciones en tiempo real (auto-parry, esquivar, farmeo reactivo)
Conocimiento general, no específico de ningún juego; verificar cada punto en el juego concreto.
- Estas funciones suelen ser un bucle (Heartbeat) que: (1) lee estado replicado del juego (posición, velocidad, objetivo,
  atributos, Values, datos de controllers), (2) calcula CUÁNDO actuar (tiempo hasta el impacto, distancia/velocidad,
  compensando ping), y (3) ejecuta la acción con la vía nativa del propio cliente (callback o remote con los argumentos reales).
- Dex/explorer da la estructura; un remote spy que solo REGISTRA las llamadas del propio juego da los argumentos reales
  de la acción manual; getgc/upvalues da estado interno. Pero la clave es entender la lógica: qué dato dispara la acción
  y qué valida el servidor (ventanas de tiempo, cooldowns, costes).
- Método: hacer la acción a mano → registrar qué ejecuta el cliente → identificar la condición de estado que la
  desencadena → reproducir esa condición con buen timing → medir resultados (aciertos/fallos) en pruebas repetidas.
- Si el servidor decide el resultado, el cliente solo puede mejorar el timing; no hay atajos fiables.
- Fuera de alcance (ver principio 6): técnicas para evadir la detección de anticheat.

## Anexo B: escalar a muchos juegos
- Un perfil por juego (`docs/games/<JUEGO>.md`) y un módulo por juego, cargado por PlaceId (el hub ya lo hace para RCU).
- Reutilizar utilidades comunes (buscar módulo por ruta, require seguro, recorrer protos con closures vivos, volcado compacto).
- Antes de cada sesión, comprobar la versión del juego: si cambió, re-verificar los hallazgos clave del perfil.
- Empezar siempre por lo más barato: catálogos de datos y callbacks de UI; dejar para después lo dependiente del servidor.

## Prompt corto para pegar en un chat nuevo
"Sigue docs/METHODOLOGY.md (obligatoria): ingeniería inversa dirigida, evidencia etiquetada, solo lectura hasta localizar
el callback nativo, prueba mínima y luego integración. Lee AGENTS.md y el perfil docs/games/<JUEGO>.md. Objetivo: <función>.
No inventes argumentos ni repitas auditorías genéricas."
