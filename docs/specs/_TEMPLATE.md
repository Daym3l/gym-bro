---
id: YYYYMMDD-slug
type: feat | fix
status: draft            # draft → approved (solo lo cambia el humano)
risk: bajo | medio | alto
implementer_model: sonnet | opus
---

# <Título>

## Qué
<!-- Problema y resultado esperado, para quién. En un bug: comportamiento actual vs. esperado y pasos para reproducir. -->

### Criterios de aceptación
- **AC-1** — Given <contexto> When <acción> Then <resultado observable>
- **AC-2** — Given ... When ... Then ...

### Casos de borde
- Entrada vacía o nula: ...
- Valor fuera de rango: ...
- Fallo de red, servicio o permisos: ...

## Cómo
<!-- Enfoque técnico, módulos afectados, patrones existentes que se reutilizan, decisiones y alternativas descartadas. -->

### Alcance
- Archivos/carpetas permitidos:
- Archivos/carpetas prohibidos:
- Dependencias nuevas: NO
- Rutas de riesgo alto tocadas: ninguna

### Datos sensibles
Ninguno / describir y cómo se tratan.

## Tareas
| # | Tarea | Criterios | Archivos |
|---|---|---|---|
| T1 | ... | AC-1 | ... |
| T2 | ... | AC-2 | ... |

## Preguntas abiertas
- ...

## Definición de terminado
- [ ] Cada AC tiene un test etiquetado que falló antes de implementar
- [ ] Compuertas en verde
- [ ] Sin cambios fuera de alcance
- [ ] Revisores sin hallazgos bloqueantes; approver: APRUEBA
- [ ] Ok humano antes del PR
