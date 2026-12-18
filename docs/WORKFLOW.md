# Flujo Kaydo

```
/kaydo-spec <bug o tarea>
 1. spec-writer (opus)          → docs/specs/<id>.md  (Qué / Cómo / Tareas), status: draft
 2. ⛔ HUMANO revisa y pone status: approved

/kaydo-run <id>
 3. implementer (opus|sonnet)   → rama feat|fix/<slug>; por tarea: test ROJO → código → test VERDE
 4. compuertas deterministas    → pnpm gates: pgTAP, web, móvil, tokens  (falla → vuelve a 3, sin revisores)
 5. en paralelo, contexto limpio y solo lectura:
      code-reviewer (sonnet)     → spec, arquitectura, estilos, componentes
      security-reviewer (opus)   → vulnerabilidades con escenario de explotación
 6. approver (opus)             → APRUEBA | RECHAZA (vuelve a 3) | ESCALA
      máximo 3 iteraciones; después escala al humano

 7. ⛔ HUMANO da el ok
/kaydo-pr <id>                   → push + PR → CI / gates → merge humano (es la aprobación) → main
```

## Por qué así
- **Dos controles humanos:** la spec define la intención y el PR define qué entra. Todo lo demás es automatizable.
- **Revisores sin herramientas de escritura ni Bash:** lo que impide que modifiquen código no es el prompt, es que no tienen la herramienta. Reciben el diff ya generado por el orquestador.
- **Compuertas antes que revisores:** no se gasta un modelo caro en revisar algo que no compila.
- **Límite de 3 iteraciones:** una spec mal escrita no consume tokens indefinidamente.
- **TDD con test rojo obligatorio:** un test que pasa antes de implementar no prueba nada.

## Artefactos por ejecución (`.kaydo/runs/<id>/`, ignorados por git)
`iteration.txt`, `gates.log`, `diff.patch`, `review-code.md`, `review-security.md`, `approval.md`.

## Límites conocidos
- Los subagentes no pueden invocarse entre sí: el orquestador es la sesión principal mediante los comandos.
- El implementer escribe tanto los tests como el código. La mitigación es que cada test mapea a un AC aprobado por el humano y el code-reviewer verifica ese mapeo. No es una garantía.
- Las reglas de los `.md` son instrucciones, no controles. Los controles reales son: herramientas por agente, `.claude/settings.json`, la CI bloqueante, la protección de rama y `CODEOWNERS`.
