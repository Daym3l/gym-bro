# AGENTS.md — reglas comunes para todos los agentes

> Basado en la plantilla Kaydo (`kaydo_code_agent`), adaptada al monorepo de gym-bro.

## Proyecto
- Nombre: Gym Bro (repo `gym-bro`)
- Stack: monorepo pnpm — Supabase (Postgres + PostGIS, Auth, RLS, RPCs, Edge Functions) · Next.js App Router + Tailwind + shadcn/ui (`apps/web`) · Flutter, Android primero (`apps/mobile`)
- Idioma de la UI: español (Cuba)
- Descripción corta: plataforma de fitness para personas (rutinas y entrenamientos) y SaaS para gimnasios (sedes, socios, cobros, acceso, aparatos), pensada para Cuba: pagos manuales, conectividad inestable, Android fuera de Play Store.
- Plan y decisiones: `README.md`. Tareas de la fase actual: `docs/fase-0.md`.

## Comandos de verificación (compuertas deterministas)
Todas pasan por `scripts/gates.sh`, el mismo script que usa la CI. Un área cuya app aún no existe se salta con aviso.

| Compuerta | Comando |
|---|---|
| Instalar | `pnpm install --frozen-lockfile` (y `flutter pub get` en `apps/mobile`) |
| Todas | `pnpm gates` |
| Base de datos (pgTAP) | `scripts/gates.sh db` — requiere `pnpm db:start` antes |
| Web: lint · tipos · tests · build | `scripts/gates.sh web` |
| Móvil: formato · analyze · tests | `scripts/gates.sh mobile` |
| Tokens generados al día | `scripts/gates.sh tokens` |
| Un solo test SQL | `pnpm exec supabase test db supabase/tests/database/<archivo>.test.sql` |
| Un solo test web | `pnpm --filter ./apps/web exec vitest run <ruta>` |
| Un solo test móvil | `cd apps/mobile && flutter test <ruta>` |

Ejecuta siempre `db` y las áreas que toque la spec. Una compuerta en rojo bloquea todo el flujo. Nunca se desactiva, se salta ni se edita para que pase.

## Contexto que todo agente lee antes de actuar
1. Este archivo.
2. `CLAUDE.md` (arquitectura y sistema de diseño).
3. `docs/RISK_MAP.md` (qué rutas son de riesgo alto).
4. La spec de la tarea en `docs/specs/`.
5. El código existente del módulo afectado: imita sus patrones antes de inventar otros.

## Siempre
- Trabajar solo dentro del alcance de archivos declarado en la spec.
- Escribir primero el test, verlo fallar y después implementar (ver `docs/WORKFLOW.md`).
- Mapear cada test a un criterio de aceptación de la spec: `-- AC-1` en SQL/pgTAP, `// AC-1` en TypeScript y Dart.
- Ejecutar las compuertas antes de declarar una tarea terminada.
- Ramas desde `origin/main` (tras `git fetch origin`) y diffs contra `origin/main`: el `main` local puede estar desactualizado.
- Si algo es ambiguo: detenerse y preguntar. No suponer.

## Nunca
- Añadir dependencias sin que la spec lo autorice explícitamente.
- Tocar rutas de riesgo alto (`docs/RISK_MAP.md`) sin que la spec lo declare y lo marque como riesgo alto.
- Leer, pedir, imprimir o commitear secretos (`.env*`, `supabase/.env`, llaves, tokens, `key.properties`, `*.jks`, `*.keystore`).
- Usar datos o credenciales de producción o de staging. Solo Supabase local.
- Ejecutar comandos de Supabase contra un proyecto remoto (`supabase link`, `db push`, `migration repair`, `secrets`, `functions deploy`).
- Hacer push a `main`, force push o merge. El PR lo crea el flujo solo tras el ok humano.
- Modificar o borrar tests existentes para que pasen; si un test existente falla, se reporta.
- Desactivar compuertas de CI, reglas de lint, el chequeo de tipos o `flutter analyze`.

## Reglas específicas del proyecto

### Base de datos (fuente única de verdad)
- Todo cambio de esquema va en una migración nueva (`pnpm exec supabase migration new <nombre>`). Nunca se edita una migración que ya está en `origin/main`.
- **Multi-tenant:** toda tabla de negocio lleva `gym_id` y está protegida por RLS. Un gimnasio nunca ve datos de otro; cada política nueva lleva tests pgTAP de aislamiento.
- Toda tabla nueva activa RLS en la misma migración que la crea (`enable row level security`). Sin políticas queda cerrada; las políticas pueden llegar en otra tarea si la spec lo dice.
- Funciones `security definer`: siempre `stable` o `volatile` explícito, `set search_path = ''` y nombres calificados con esquema.
- La lógica de negocio (vencimientos, confirmación de pagos, validaciones) vive en RPCs y triggers. Web y móvil solo presentan y llaman; no se duplica lógica entre TypeScript y Dart.
- Tras cambiar el esquema: `pnpm exec supabase gen types typescript --local > packages/db-types/...` y se versiona.

### Dinero
- Los pagos no se editan ni se borran: un error se corrige con una fila de reverso.
- Cada pago guarda su moneda (`CUP`, `USD` o `EUR`). Nunca se convierte entre monedas; los totales van por moneda.
- `UNIQUE (gym_id, transaction_id)` en pagos por Transfermóvil.

### Identidad y privacidad
- Un socio nunca se vincula a una cuenta automáticamente por email o teléfono: solo por código de invitación o solicitud aceptada.
- La ubicación del usuario no se guarda: solo se usa como parámetro de consulta.
- Las medidas corporales son de la persona; el entrenador solo las ve si el socio lo permite.
- Las rutinas personales no las ve ningún gimnasio.

### Tiempo
- Zona horaria por gimnasio (`gyms.timezone`, por defecto `America/Havana`). Fechas en BD como `timestamptz`; nunca se asume la zona del servidor.

### Web (Next.js)
- Leer `node_modules/next/dist/docs/` antes de usar APIs de Next: la versión puede diferir de lo que conoce el modelo.
- Nunca importar el cliente de servidor de Supabase en componentes `'use client'`.
- El cliente con service role solo en servidor y solo donde la spec lo declare (riesgo alto).
- Validación con Zod también en el servidor (server actions y route handlers).
- Variables `NEXT_PUBLIC_*` son públicas: nunca contienen secretos.
- Rutas del panel bajo `/g/[slug]`; un gimnasio ajeno responde 404, nunca sus datos.

### Móvil (Flutter)
- Un solo gestor de estado (el que fije la tarea 0.12); no mezclar.
- Tests de widget para UI y unitarios para lógica; nada de lógica de negocio dentro de widgets.
- Tokens de sesión en `flutter_secure_storage`, nunca en `SharedPreferences`.
- Registro de entrenamientos y check-in deben funcionar sin conexión.
- `AndroidManifest.xml`, `build.gradle*`, firma y flavors son riesgo alto.

### Diseño
- Colores, tipografías y espaciados salen de `packages/design-tokens/` (archivos generados); nunca valores sueltos en el código. Ver `CLAUDE.md`.
