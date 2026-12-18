---
description: Fase 7 — tras tu ok, hace push de la rama y crea el PR. Solo se usa después de /kaydo-run aprobado.
argument-hint: <spec-id>
---
Spec: `docs/specs/$ARGUMENTS.md`.

1. Comprueba que `.kaydo/runs/$ARGUMENTS/approval.md` dice `DECISIÓN: APRUEBA`. Si no, detente.
2. Comprueba que la rama actual no es `main` y que el árbol está limpio.
3. Haz push de la rama al remoto (`git push -u origin <rama>`). Nunca force push.
4. Crea el PR contra `main` con `gh pr create --base main`, usando `.github/pull_request_template.md` y rellenando:
   enlace a la spec, riesgo, tareas y criterios cumplidos, resultado de compuertas y hallazgos menores.
5. Devuelve la URL del PR. El merge lo hace el humano tras pasar la CI (`CI / gates`): su merge es la aprobación.
