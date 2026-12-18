---
description: Fase 1 — analiza un bug o tarea y genera la spec en borrador. Se detiene para tu aprobación.
argument-hint: <descripción del bug o la tarea>
---
Entrada del usuario: $ARGUMENTS

1. Invoca el subagente `spec-writer` con la entrada completa del usuario.
2. Muestra al usuario: ruta de la spec, resumen de Qué/Cómo/Tareas, nivel de riesgo, modelo recomendado para el implementer y las preguntas abiertas.
3. **Detente.** No invoques al implementer. Indica al usuario que revise la spec, la edite si hace falta,
   cambie `status: draft` por `status: approved` y ejecute `/kaydo-run <spec-id>`.
