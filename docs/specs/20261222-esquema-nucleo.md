---
id: 20261222-esquema-nucleo
type: feat
status: approved         # draft → approved (solo lo cambia el humano)
risk: alto
implementer_model: opus
---

# Esquema núcleo: profiles, gyms, branches, gym_staff y members (tarea 0.3)

## Qué
La base solo tiene PostGIS. Hacen falta las cinco tablas de identidad y sedes sobre las que se apoya el resto del proyecto, con las reglas de integridad en Postgres y los tipos de TypeScript versionados.

Al terminar, la base rechaza por sí misma los datos inválidos y las cinco tablas quedan cerradas por RLS, sin políticas, hasta la tarea 0.6.

**Fuera de alcance:** trigger de perfil (0.4), `is_gym_staff` / `is_gym_member` (0.5), políticas RLS, `grant`/`revoke` y matriz de aislamiento (0.6), `nearby_branches` (0.7), seed (0.8), y pagos, planes e invitaciones (Fase 1).

### Criterios de aceptación

**Migración y RLS**
- **AC-1** — Given una base vacía When se ejecuta `pnpm db:reset` Then termina con código 0 y existen en `public` las cinco tablas con las columnas de «Cómo».
- **AC-2** — Given la migración aplicada When se consulta `pg_class.relrowsecurity` Then es `true` en las cinco tablas.
- **AC-3** — Given el rol `anon` When intenta insertar una fila válida en cada una de las cinco tablas Then falla con `42501`.

**`gyms`**
- **AC-4** — Given un gimnasio con slug `demo` When se inserta otro con slug `demo` Then falla con `23505`.
- **AC-5** — Given un slug vacío, con mayúsculas, espacios, tildes o guion al inicio o al final When se inserta Then falla con `23514` (`gyms_slug_format`); `gym-bro-1` se acepta.
- **AC-6** — Given un gimnasio sin `timezone` When se inserta Then queda `America/Havana`; con `Marte/Olimpo` falla con `22023`, y con cadena vacía se rechaza.
- **AC-7** — Given `accepted_currencies` When vale `{CUP}`, `{USD}`, `{EUR}` o `{CUP,USD,EUR}` Then se acepta; vacío, repetido (`{CUP,CUP}`) o con un elemento nulo falla con `23514`, `{MLC}` con `22P02` y omitido con `23502`.
- **AC-8** — Given un nombre de solo espacios When se inserta el gimnasio Then falla con `23514`.

**`profiles`**
- **AC-9** — Given un `id` que no existe en `auth.users` When se inserta el perfil Then falla con `23503`; un segundo perfil con el mismo `id` falla con `23505`.
- **AC-10** — Given un usuario de `auth.users` When se crea su perfil sin nombre, apellidos ni estatura Then se acepta.
- **AC-11** — Given `height_m` When vale 0.50, 1.78 o 3.00 Then se acepta; 0.49 y 3.01 fallan con `23514`, y 178 (centímetros por error) con `22003`.
- **AC-12** — Given una persona con perfil y sin rol de staff When se borra su fila de `auth.users` Then su perfil desaparece.

**`branches`**
- **AC-13** — Given un `gym_id` inexistente When se inserta la sede Then falla con `23503`; con `gym_id` nulo, con `23502`.
- **AC-14** — Given la tabla When se consulta el catálogo Then `location` es `geography(Point,4326)` y tiene un índice GIST.
- **AC-15** — Given una sede sin `is_public` When se inserta Then queda en `false`.
- **AC-16** — Given una sede sin `location` When es `is_public = true` Then falla con `23514`; con `is_public = false` se acepta.
- **AC-17** — Given un nombre de solo espacios When se inserta la sede Then falla con `23514`.
- **AC-31** — Given `opening_hours` When vale `Mo-Fr 06:00-21:00`, `Mo-Fr 06:00-12:00,14:00-21:00; Sa 08:00-13:00`, `Mo,We,Fr 06:00-24:00` o nulo Then se acepta; `L-V 6:00-21:00`, `Mo-Fr 6:00-21:00`, `Mo-Fr 25:00-26:00`, `Mo-Fr` y la cadena vacía fallan con `23514` (`branches_opening_hours_format`).

**`gym_staff`**
- **AC-18** — Given `role` When vale `owner`, `reception` o `trainer` Then se acepta; `admin` falla con `22P02` y nulo con `23502`.
- **AC-19** — Given una persona que es `owner` en el gimnasio A When se inserta otra vez como `owner` en A Then falla con `23505`; como `trainer` en A se acepta, y como `owner` en el gimnasio B también.
- **AC-20** — Given un `gym_id` o un `user_id` inexistente When se inserta Then cada caso falla con `23503`.
- **AC-21** — Given staff del gimnasio A When su `branch_id` es de una sede de B Then falla con `23503`; con una sede de A o nulo se acepta.
- **AC-22** — Given una persona con rol de staff When se borra su fila de `auth.users` Then falla con `23503` y todo se conserva.
- **AC-23** — Given una sede con staff asignado When se borra Then falla con `23503`.

**`members`**
- **AC-24** — Given un socio sin teléfono ni email (nulos, vacíos o de solo espacios) When se inserta Then falla con `23514` (`members_contact_required`); con uno solo de los dos se acepta.
- **AC-25** — Given nombre o apellidos When son nulos Then falla con `23502`; de solo espacios, con `23514`.
- **AC-26** — Given un socio vinculado a una cuenta en el gimnasio A When se inserta otro socio de A con el mismo `user_id` Then falla con `23505`; en B se acepta, y varios socios de A con `user_id` nulo también.
- **AC-27** — Given un `gym_id` o un `user_id` inexistente When se inserta Then cada caso falla con `23503`.
- **AC-28** — Given un socio vinculado y sin rol de staff When se borra su cuenta de `auth.users` Then la ficha se conserva con `user_id` nulo.
- **AC-29** — Given un gimnasio con sedes, staff o socios When se borra Then falla con `23503` en cada uno de los tres casos.
- **AC-32** — Given un socio de A con teléfono `+53 5555 1234` When se inserta otro de A con `+5355551234` Then falla con `23505` (`members_gym_id_phone_key`); en B se acepta, y varios socios de A con teléfono nulo o vacío también.
- **AC-33** — Given un socio de A con email `ana@example.com` When se inserta otro de A con ` Ana@Example.com ` Then falla con `23505` (`members_gym_id_email_key`); en B se acepta, y varios socios de A con email nulo o vacío también.

**Tipos**
- **AC-30** — Given la base recién reseteada When se ejecuta `pnpm exec supabase gen types typescript --local | diff - packages/db-types/database.types.ts` Then no hay diferencias, el archivo está versionado e incluye las cinco tablas y los enums `gym_role` y `currency`.

### Casos de borde
- Entrada vacía o nula: cubierta en AC-5 a AC-8, AC-10, AC-13, AC-17, AC-18, AC-24 y AC-25.
- Valor fuera de rango: AC-7, AC-11, AC-18 y AC-31. El horario solo valida el formato: no detecta tramos solapados ni días repetidos. Latitud y longitud invertidas (`23, -82`) son un punto válido para Postgres: no se detectan aquí, le toca a la pantalla del pin.
- Mismo teléfono con y sin prefijo de país (`+53 5555 1234` y `5555 1234`): se consideran distintos hasta que la Fase 1 fije el formato.
- Varios socios con el teléfono vacío o el email vacío: se permite; solo se comparan los valores informados.
- Permisos: sin políticas, `anon` y `authenticated` no leen ni escriben. Es lo esperado hasta la 0.6.

## Cómo
Una sola migración, creada con `pnpm exec supabase migration new esquema_nucleo`. Mientras no esté en `origin/main` puede editarse entre tareas.

### Tablas
Todas llevan `created_at timestamptz not null default now()`. Salvo `profiles`, todas llevan `id uuid primary key default gen_random_uuid()`. Las FK sin acción indicada usan el valor por defecto (`no action`).

| Tabla | Columnas | Constraints con nombre |
|---|---|---|
| `gyms` | `name text not null`, `slug text not null`, `timezone text not null default 'America/Havana'`, `accepted_currencies public.currency[] not null` | `gyms_slug_key`, `gyms_name_not_blank`, `gyms_slug_format`, `gyms_timezone_valid`, `gyms_currencies_valid` |
| `profiles` | `id uuid` PK, `first_name text`, `last_name text`, `height_m numeric(3, 2)` | `profiles_id_fkey` → `auth.users(id) on delete cascade`, `profiles_height_m_range` |
| `branches` | `gym_id uuid not null`, `name text not null`, `address text`, `municipality text`, `province text`, `location extensions.geography(Point, 4326)`, `opening_hours text`, `is_public boolean not null default false` | `branches_gym_id_fkey`, `branches_gym_id_id_key` (`unique (gym_id, id)`), `branches_name_not_blank`, `branches_public_has_location`, `branches_opening_hours_format` |
| `gym_staff` | `gym_id uuid not null`, `user_id uuid not null`, `role public.gym_role not null`, `branch_id uuid` | `gym_staff_gym_id_fkey`, `gym_staff_user_id_fkey` → `profiles(id)`, `gym_staff_branch_fkey` (`(gym_id, branch_id)` → `branches (gym_id, id)`), `gym_staff_gym_id_user_id_role_key` (`unique (gym_id, user_id, role)`) |
| `members` | `gym_id uuid not null`, `user_id uuid`, `first_name text not null`, `last_name text not null`, `phone text`, `email text` | `members_gym_id_fkey`, `members_user_id_fkey` → `profiles(id) on delete set null`, `members_gym_id_user_id_key`, `members_names_not_blank`, `members_contact_required` |

Índices únicos de `members`, que ignoran separadores, espacios y mayúsculas: `members_gym_id_phone_key` y `members_gym_id_email_key`.

Índices adicionales: GIST en `branches(location)`; `gym_staff(user_id)` y `members(user_id)`, que usarán las funciones de la 0.5.

### Expresiones que conviene fijar
```sql
-- gyms_slug_format
slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$'

-- gyms_timezone_valid: una zona desconocida lanza 22023
btrim(timezone) <> ''
  and (timestamp '2000-01-01 00:00' at time zone timezone) is not null

-- gyms_currencies_valid: rechaza vacío, repetidos y elementos nulos
cardinality(accepted_currencies) > 0
  and cardinality(accepted_currencies) =
      (accepted_currencies @> '{CUP}'::public.currency[])::int
    + (accepted_currencies @> '{USD}'::public.currency[])::int
    + (accepted_currencies @> '{EUR}'::public.currency[])::int

-- profiles_height_m_range (nulo permitido)
height_m between 0.50 and 3.00

-- branches_opening_hours_format (nulo permitido)
opening_hours ~ '^(Mo|Tu|We|Th|Fr|Sa|Su)([-,](Mo|Tu|We|Th|Fr|Sa|Su))* ([01][0-9]|2[0-3]):[0-5][0-9]-(([01][0-9]|2[0-3]):[0-5][0-9]|24:00)(,([01][0-9]|2[0-3]):[0-5][0-9]-(([01][0-9]|2[0-3]):[0-5][0-9]|24:00))*(; (Mo|Tu|We|Th|Fr|Sa|Su)([-,](Mo|Tu|We|Th|Fr|Sa|Su))* ([01][0-9]|2[0-3]):[0-5][0-9]-(([01][0-9]|2[0-3]):[0-5][0-9]|24:00)(,([01][0-9]|2[0-3]):[0-5][0-9]-(([01][0-9]|2[0-3]):[0-5][0-9]|24:00))*)*$'

-- members_contact_required
coalesce(nullif(btrim(phone), ''), nullif(btrim(email), '')) is not null

-- teléfono y email únicos por gimnasio
create unique index members_gym_id_phone_key on public.members
  (gym_id, (nullif(regexp_replace(phone, '[^0-9]', '', 'g'), '')));
create unique index members_gym_id_email_key on public.members
  (gym_id, (nullif(lower(btrim(email)), '')));
```

### Decisiones
- **Enums `gym_role` y `currency`** en vez de `text` + `CHECK`: los tipos de TypeScript salen como uniones y no como `string`, y la 0.5 y los pagos los reutilizan. Contrapartida: quitar un valor más adelante es costoso; añadirlo, no.
- **FK compuesta de `gym_staff` a `branches`:** impide en la base, sin trigger, asignar a alguien una sede de otro gimnasio. Con `branch_id` nulo no se comprueba.
- **Un rol por fila en `gym_staff`:** quien es dueño y entrenador tiene dos filas. Las funciones de la 0.5 deben comprobar si existe alguna fila con el rol pedido, no leer «el» rol. Cada fila admite una sola sede; `branch_id` nulo significa todas.
- **Horario en un subconjunto de la notación `opening_hours` de OpenStreetMap:** días en inglés abreviado y horas de 24 h, en la hora local del gimnasio. Permite calcular «abierto ahora» más adelante; la interfaz lo mostrará en español («L-V 6:00-21:00»).
- **`user_id` apunta a `profiles`**, no a `auth.users`: toda persona tiene perfil y la API puede unir ambas tablas.
- **Nombres opcionales en `profiles`:** quien entra con código por email no trae nombre, y la 0.4 debe poder crear su fila.
- **RLS:** `alter table ... enable row level security` justo después de cada `create table`. Sin políticas ni `grant`/`revoke`.
- **Tipos:** el archivo es `packages/db-types/database.types.ts`, generado con el comando de `AGENTS.md`. `location` saldrá como `unknown`: es normal, no se corrige a mano. El `package.json` del paquete llegará con su primer consumidor (0.11).

### Tests
Un archivo por tabla en `supabase/tests/database/`, con el estilo de `000_postgis.test.sql` (`begin`, `plan`, descripciones en español, `finish`, `rollback`) y la etiqueta `-- AC-n`.

- `throws_ok` con cuatro argumentos (sql, código, mensaje, descripción). En `23514`, `23505` y `23503` se comprueba el mensaje, que incluye el nombre de la constraint; así un test no pasa por el fallo de otra.
- La 0.4 creará perfiles por trigger. Para que estos tests sigan valiendo sin tocarlos, los perfiles de apoyo se insertan con `on conflict (id) do nothing`. En AC-9, la FK se prueba con un `id` sin usuario.
- No se escribe un test que exija «cero políticas»: la 0.6 lo rompería.
- `branches_gym_id_id_key` no se puede violar sin violar antes la PK: se comprueba en el catálogo con `col_is_unique`, junto a AC-21.
- `gates.sh db` no resetea la base: hay que ejecutar `pnpm db:reset` antes tras cada cambio de la migración.
- AC-1 y AC-30 se verifican además con sus comandos; la salida se anota en el PR.

### Alcance
- Archivos/carpetas permitidos:
  - `supabase/migrations/<timestamp>_esquema_nucleo.sql` (nuevo)
  - `supabase/tests/database/010_gyms.test.sql`, `011_profiles.test.sql`, `012_branches.test.sql`, `013_gym_staff.test.sql`, `014_members.test.sql`, `015_rls_activado.test.sql` (nuevos)
  - `packages/db-types/database.types.ts` (generado) y `packages/db-types/README.md`
  - Ya modificados junto con esta spec, el implementer no los toca: `README.md`, `CLAUDE.md`, `AGENTS.md` y `docs/fase-0.md` (roles, monedas y contacto único)
- Archivos/carpetas prohibidos: todo lo demás; en particular `supabase/migrations/20261218071623_enable_postgis.sql`, `supabase/tests/database/000_postgis.test.sql`, `supabase/config.toml`, `supabase/seed.sql`, `supabase/functions/`, `scripts/`, `.github/`, `.claude/`, `apps/`, `package.json` y `pnpm-lock.yaml`.
- Dependencias nuevas: NO
- Rutas de riesgo alto tocadas: la migración, por `enable row level security` en las cinco tablas. No incluye políticas, `grant`/`revoke`, `security definer` ni triggers sobre `auth.*`; la FK a `auth.users` no modifica esa tabla.

### Datos sensibles
Las tablas guardarán datos personales: nombre, teléfono y email de socios, y estatura de la persona. Quedan cerradas por RLS desde su creación. Los tests usan solo datos ficticios (emails `@example.com`) y terminan en `rollback`. No se guarda la ubicación de ningún usuario: `location` es de la sede.

## Tareas
Van en orden, porque comparten la migración y cada tabla depende de las anteriores. Cada tarea de tabla incluye su `enable row level security` y su parte de `015_rls_activado.test.sql`.

| # | Tarea | Criterios | Archivos |
|---|---|---|---|
| T1 | Crear la migración con los enums y `gyms` | AC-1 a AC-8 (`gyms`) | migración, `010_gyms`, `015_rls_activado` |
| T2 | Añadir `profiles` | AC-1 a AC-3 (`profiles`), AC-9 a AC-12 | migración, `011_profiles`, `015_rls_activado` |
| T3 | Añadir `branches` y su índice GIST | AC-1 a AC-3 (`branches`), AC-13 a AC-17, AC-31, AC-29 (sedes) | migración, `012_branches`, `015_rls_activado` |
| T4 | Añadir `gym_staff` | AC-1 a AC-3 (`gym_staff`), AC-18 a AC-23, AC-29 (staff) | migración, `013_gym_staff`, `015_rls_activado` |
| T5 | Añadir `members` | AC-1 a AC-3 (`members`), AC-24 a AC-28, AC-32, AC-33, AC-29 (socios) | migración, `014_members`, `015_rls_activado` |
| T6 | Generar los tipos y documentar el comando en el README del paquete | AC-30 | `packages/db-types/` |

## Decisiones del humano (2026-12-22)
- **Roles:** dueño, recepción y entrenador. No hay rol de administrador. El socio va en `members`, no en `gym_staff`.
- **Varios roles:** una persona puede tener más de uno en el mismo gimnasio, y además ser socia.
- **Horario:** en formato estándar, no texto libre.
- **Estatura:** en metros con dos decimales (`1.78`).
- **Monedas:** `CUP`, `USD` y `EUR`. Un gimnasio nuevo no trae ninguna por defecto: las indica quien lo crea.
- **Teléfono y email del socio:** únicos dentro de cada gimnasio; en otro gimnasio pueden repetirse. Su formato se validará en la Fase 1.
- **Borrado de una cuenta:** se borra el perfil y la ficha de socio se conserva sin vínculo; si la persona es staff, se bloquea hasta quitarle el rol.
- **Sede sin ubicación:** se permite mientras no sea pública.
- **Tipos al día en la CI:** se añade en la tarea 0.13; aquí se verifica a mano con AC-30.

## Preguntas abiertas
Ninguna.

## Definición de terminado
- [ ] Cada AC tiene un test etiquetado que falló antes de implementar (AC-30: su comando falló antes de generar el archivo)
- [ ] Cada `CHECK`, `UNIQUE` y `FOREIGN KEY` de la migración tiene al menos un test
- [ ] `pnpm db:reset` y compuertas en verde
- [ ] Sin cambios fuera de alcance
- [ ] Revisores sin hallazgos bloqueantes; approver: APRUEBA
- [ ] Ok humano antes del PR
