---
description: Fases 2 a 6 — implementa una spec aprobada, la verifica, la revisa y la aprueba o la devuelve (máx. 3 iteraciones).
argument-hint: <spec-id>
---
Spec: `docs/specs/$ARGUMENTS.md`. Carpeta de trabajo: `.kaydo/runs/$ARGUMENTS/`.

## 0. Precondiciones
- Lee la spec. Si `status` no es `approved`, detente y dilo.
- Crea la carpeta de trabajo. Si `iteration.txt` no existe, escribe `1`.

## Bucle (máximo 3 iteraciones)
1. **Implementar.** Invoca el subagente `implementer` con el spec-id. Si la spec indica `implementer_model: sonnet`,
   indícalo al invocarlo. En iteraciones > 1, indícale que lea `approval.md`.
2. **Compuertas deterministas.** Ejecuta tú (no un agente) `pnpm gates` (todas las áreas, como en la CI)
   y guarda la salida completa en `gates.log`. Si alguna falla: escribe el fallo en `approval.md` como corrección,
   incrementa la iteración y vuelve al paso 1 sin lanzar revisores.
3. **Diff.** Haz `git fetch origin` y guarda `git diff origin/main...HEAD` en `diff.patch`.
4. **Revisión en paralelo, contexto limpio.** Invoca en el mismo turno `code-reviewer` y `security-reviewer`
   pasándoles solo el spec-id y las rutas de los archivos. No les pases tu razonamiento ni el del implementer.
   Guarda sus respuestas en `review-code.md` y `review-security.md`.
5. **Aprobación.** Invoca `approver`. Guarda su respuesta en `approval.md`.
   - `APRUEBA` → sal del bucle y ve a "Entrega".
   - `RECHAZA` → incrementa `iteration.txt`. Si supera 3, ve a "Escalado"; si no, vuelve al paso 1.
   - `ESCALA` → ve a "Escalado".

## Entrega
Muestra al usuario el resumen del approver, la rama, los commits, el resultado de las compuertas y los hallazgos menores.
**Detente.** Indica que, si da el ok, ejecute `/kaydo-pr $ARGUMENTS`. No hagas push ni crees el PR.

## Escalado
Muestra al usuario por qué se detuvo (spec ambigua o 3 iteraciones sin cumplir), los últimos hallazgos y qué
decisión necesita de él. **Detente.**
