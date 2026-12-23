# AGENTS.md — LEER ANTES DE TRABAJAR EN ESTE REPOSITORIO

Aplica a cualquier IA (Claude, ChatGPT, otras) y a cualquier desarrollador.

1. Lee `docs/METHODOLOGY.md`. Es **obligatoria** para toda investigación, diagnóstico, implementación o modificación.
2. Lee el perfil del juego en `docs/games/<JUEGO>.md` (RCU: `docs/games/RCU.md`). Si no existe, créalo desde `docs/games/_TEMPLATE.md` antes de investigar.
3. Revisa los hallazgos previos. No repitas diagnósticos ya resueltos; investiga únicamente el dato que falta.
4. Trabaja solo en la rama de pruebas (`test/rcu-module-sync`). Nunca modifiques `main`, hagas merges, publiques releases, borres ramas ni reescribas historial sin autorización explícita.
5. Documenta cada hallazgo nuevo en el perfil (VERIFICADO / INFERIDO / DESCONOCIDO) en el mismo cambio. Si la metodología cambia, actualiza `docs/METHODOLOGY.md` y mantén coherente el perfil.
6. No presentes hipótesis como hechos. No inventes argumentos de funciones. No toques lo que ya funciona sin una razón demostrada.
7. Cambios pequeños y reversibles. `testhub.lua` (~288 KB) y `Modules/RCU.module.lua` (~190 KB) son demasiado grandes para reescribirlos con herramientas de GitHub: usa parches/overlays pequeños o divide en módulos.
