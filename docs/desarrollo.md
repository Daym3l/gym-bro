# Desarrollo

## Requisitos

- Node 22
- pnpm 10 (`corepack enable` o `npm i -g pnpm@10`)
- Docker (lo usa Supabase local)
- Flutter: se necesitará a partir de la tarea 0.12 (app móvil)

## Primeros pasos

```bash
git clone https://github.com/<organización>/gym-bro.git
cd gym-bro
pnpm install
pnpm db:start     # levanta Supabase local (la primera vez descarga imágenes de Docker)
```

## Base de datos local

| Comando | Qué hace |
|---|---|
| `pnpm db:start` | Levanta Supabase local |
| `pnpm db:stop` | Lo detiene |
| `pnpm db:reset` | Recrea la base y aplica todas las migraciones y el seed |
| `pnpm db:test` | Ejecuta los tests pgTAP de `supabase/tests/database/` |

Servicios locales:

- Studio: http://127.0.0.1:54323
- Mailpit (correos enviados, por ejemplo los códigos de acceso): http://127.0.0.1:54324
- API: http://127.0.0.1:54321
- Postgres: `postgresql://postgres:postgres@127.0.0.1:54322/postgres`

Los cambios de esquema van siempre en una migración nueva: `pnpm exec supabase migration new <nombre>`.

## Datos de prueba

`pnpm db:reset` carga `supabase/seed.sql`: dos gimnasios ficticios con sus sedes, su personal y 10 fichas de socio.
`pnpm db:start` solo lo carga al crear la base: si ya tenías una, ejecuta `pnpm db:reset`.

| Correo | Nombre | Gimnasio Demo (`demo`) | Gimnasio Ejemplo (`ejemplo`) |
|---|---|---|---|
| `duena.demo@example.com` | Dalia Prueba | Dueña | — |
| `recepcion.demo@example.com` | Rita Prueba | Recepción, solo Sede Centro | — |
| `entrenador.demo@example.com` | Ernesto Prueba | Entrenador | Socio |
| `dueno.ejemplo@example.com` | Darío Prueba | — | Dueño y entrenador |
| `socio.demo@example.com` | Pablo Prueba | Socio | — |
| `socio.ambos@example.com` | Sonia Prueba | Socia | Socia |
| `socio.sinnombre@example.com` | Sin nombre en el perfil | Socia, a nombre de Nora Prueba | — |
| `socio.inactivo@example.com` | Iván Prueba | Socio con la ficha desactivada | — |
| `socio.ejemplo@example.com` | Elsa Prueba | — | Socia |

Hay además tres socios sin cuenta: Tomás y Celia en Demo, y Omar en Ejemplo.

**Entrar** (cuando exista la web, tarea 0.11): escribe uno de esos correos y abre el mensaje en Mailpit,
http://127.0.0.1:54324. Ninguna cuenta tiene contraseña. Hasta la tarea 0.10 el correo trae un enlace;
después, un código de 6 dígitos. Un correo que no esté en la tabla crea una cuenta nueva sin gimnasio.

**Volver al estado inicial:** `pnpm db:reset`. Borra todo lo que hayas cambiado en la base local. Hazlo también si
`026_datos_de_prueba.test.sql` falla después de cambiar los datos a mano.

**Solo en local.** El seed nunca se carga en staging ni en producción. Contra un proyecto remoto están prohibidos:

- `supabase db push --include-seed`: carga el seed.
- `supabase db reset --linked`, o con una `--db-url` remota: borra la base y después carga el seed.
- Las ramas de vista previa de Supabase: si se activan, cargan el seed.

El seed se detiene si la base ya tiene cuentas o gimnasios, pero no puede proteger una base remota vacía.

**Tests nuevos:** todo test pgTAP nuevo empieza con esta línea, justo después de `begin;`:

```sql
truncate auth.users, public.gyms cascade; -- Parte sin el seed; el rollback final lo restaura.
```

La excepción es `026_datos_de_prueba.test.sql`, que comprueba el propio seed.

## Clave de firma de Android

Se define en la tarea 0.12. La clave (`*.jks`, `key.properties`) nunca se guarda en el repositorio.

## Compuertas

`pnpm gates` ejecuta las mismas comprobaciones que la CI (`scripts/gates.sh`): pgTAP, web, móvil y tokens.
Las áreas cuya app aún no existe se saltan con aviso. La de base de datos necesita `pnpm db:start` antes.

## Flujo con agentes (fábrica Kaydo)

Ver [WORKFLOW.md](WORKFLOW.md). En resumen:

1. `/kaydo-spec <tarea>` → spec en `docs/specs/` con `status: draft`. La revisas y pones `status: approved`.
2. `/kaydo-run <spec-id>` → rama, TDD, compuertas, revisión de código y seguridad, aprobación.
3. `/kaydo-pr <spec-id>` → push y PR. Cuando `CI / gates` está en verde, haces merge: tu merge es la aprobación.

`main` está protegida: solo entra por PR, sin push directo, sin force push.
