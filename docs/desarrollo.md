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

## Clave de firma de Android

Se define en la tarea 0.12. La clave (`*.jks`, `key.properties`) nunca se guarda en el repositorio.
