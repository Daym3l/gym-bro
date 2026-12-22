# packages/db-types

Tipos de TypeScript generados desde el esquema de Supabase local. `database.types.ts` no se edita a mano.

Tras cambiar una migración, desde la raíz del repo:

```bash
pnpm db:reset
pnpm exec supabase gen types typescript --local > packages/db-types/database.types.ts
```

Para comprobar que el archivo está al día (sin salida = al día):

```bash
pnpm exec supabase gen types typescript --local | diff - packages/db-types/database.types.ts
```

`branches.location` sale como `unknown`: el generador no conoce los tipos de PostGIS.
