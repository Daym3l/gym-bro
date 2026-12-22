---
id: 20261222-politicas-rls
type: feat
status: approved
risk: alto
implementer_model: opus
---

# Políticas RLS y suite de aislamiento (tarea 0.6)

## Qué
Las cinco tablas están cerradas: nadie lee ni escribe por la API. Esta tarea abre a cada persona solo lo que le corresponde y lo demuestra con una matriz de tests. También añade lo que falta para cumplir las reglas acordadas: desactivar socios y sedes, y no dejar nunca un gimnasio sin dueño.

**Fuera de alcance:** `nearby_branches` (0.7), seed (0.8), pantallas (0.11 y 0.12), vincular socios con cuentas y buscar a una persona para añadirla al personal (Fase 1), y rutinas (Fase 3).

### Quién puede hacer qué
Siempre dentro de su propio gimnasio. Nadie ve ni cambia datos de otro, salvo las sedes publicadas. Quien tiene varios papeles suma lo que permite cada uno. ★ = decisión del humano, con su número.

| | Visitante sin cuenta | Persona sin gimnasio | Socio | Entrenador | Recepción | Dueño |
|---|---|---|---|---|---|---|
| **Perfil: ver y editar** | No | El suyo | El suyo | El suyo | El suyo | El suyo |
| **Perfil: crear y borrar** | No | No: se crea y se borra con la cuenta | Igual | Igual | Igual | Igual |
| **Gimnasio: ver** | No ★5 | No | El suyo ★2 | El suyo | El suyo | El suyo |
| **Gimnasio: editar** | No | No | No | No | No | Sí, menos la dirección web ★1 |
| **Gimnasio: crear y borrar** | No | No | No | No | No | No: lo hace el equipo |
| **Sedes: ver** | Publicadas y activas | Publicadas y activas | Además, las activas de su gimnasio ★2 | Además, todas las de su gimnasio | Igual que el entrenador | Igual que el entrenador |
| **Sedes: crear, editar, desactivar** | No | No | No | No | No | Sí |
| **Personal: ver** | No | No | No | Solo su propio rol ★4 | Solo su propio rol ★4 | Todo, con nombres |
| **Personal: añadir, cambiar, quitar** | No | No | No | No | No | Sí, salvo al último dueño |
| **Socios: ver** | No | No | Solo su ficha | Solo nombre y apellidos | Todo | Todo |
| **Socios: dar de alta, editar, desactivar** | No | No | No | No | Sí | Sí |
| **Sedes y socios: borrar** | No | No | No | No | No | No: se desactivan |

El dueño de otro gimnasio cuenta aquí como una persona sin gimnasio.

### Criterios de aceptación
Dos formas de denegar: **error** `42501`, o **cero filas** sin error. La matriz de «Tests» fija cuál toca en cada caso.

**Desactivar**
- **AC-1** — Given las tablas `members` y `branches` When se consulta el catálogo Then tienen `is_active boolean not null default true`, y las filas existentes quedan activas.
- **AC-2** — Given un socio vinculado de A When se desactiva su ficha Then `is_gym_member(A)` da `false`; al reactivarla, `true`. La función sigue siendo `security definer`, `stable` y con `search_path` vacío. ★3

**Último dueño**
- **AC-3** — Given un gimnasio con un solo dueño When se borra su fila o se le cambia el rol Then falla con `23514` y la fila se conserva. Vale para el propio dueño y para `postgres`.
- **AC-4** — Given un gimnasio con dos dueños When se borra o se cambia uno Then se acepta, también si se quita a sí mismo; si una sola sentencia quita a los dos, falla con `23514` y ambos se conservan.
- **AC-5** — Given un gimnasio con dos dueños y dos sesiones abiertas When cada una quita a un dueño distinto antes de que la otra confirme Then la segunda espera y, al confirmar la primera, falla con `23514`. Se comprueba a mano.

**Permisos de base**
- **AC-6** — Given todas las tablas de `public` When se consulta `pg_tables` con `rowsecurity = false` Then no hay ninguna.
- **AC-7** — Given todas las tablas de `public` When se consultan los permisos de `anon` y `authenticated` Then ninguno tiene `TRUNCATE`, `REFERENCES`, `TRIGGER` ni `MAINTAIN`.
- **AC-8** — Given las cinco tablas When se comparan los permisos por columna de `anon` y `authenticated` con la tabla de «Permisos» Then coinciden exactamente en las columnas de esta spec.

**Matriz**
- **AC-9** — Given los 7 actores When cada uno hace las 4 operaciones sobre las 5 tablas Then cada una de las 140 combinaciones da el resultado de la matriz, con al menos una aserción por combinación.

**Perfil**
- **AC-10** — Given cada uno de los seis actores con cuenta When edita su nombre, apellidos y estatura Then se guarda; al intentar cambiar `id` o `created_at`, falla con `42501`; al editar el perfil de otra persona, cero filas.
- **AC-11** — Given el dueño y la recepción de A When consultan el perfil del socio y del entrenador de A Then obtienen cero filas: la estatura no se ve.

**Gimnasio**
- **AC-12** — Given el dueño de A When cambia nombre, zona horaria y monedas Then se guarda; al cambiar `slug`, `id` o `created_at`, falla con `42501`. ★1

**Sedes**
- **AC-13** — Given `anon` When consulta sedes Then ve exactamente las publicadas y activas de cualquier gimnasio, solo con las columnas públicas; pedir `is_active` o `created_at` falla con `42501`.
- **AC-14** — Given una sede publicada When el dueño la desactiva Then `anon` y el socio de A dejan de verla, el personal de A la sigue viendo y conserva `is_public = true`; al reactivarla, vuelve a verse.
- **AC-15** — Given un socio de A When consulta sedes Then ve las activas de A, publicadas o no, y las publicadas de B; con la ficha desactivada solo ve las publicadas y activas. ★2 ★3

**Personal**
- **AC-16** — Given una persona sin gimnasio, un socio, una recepción o un entrenador de A When se asigna a sí misma el rol `owner` en A Then falla con `42501`; si intenta cambiar el rol que ya tiene, cero filas.
- **AC-17** — Given el dueño de A When añade a otra persona como `owner` en A Then se acepta; en B, falla con `42501`.
- **AC-18** — Given el dueño de A When llama a `gym_staff_names(A)` Then obtiene una fila por rol con el nombre de la persona y sin la estatura; la recepción, el entrenador, el socio y el dueño de B obtienen cero filas, y `anon`, `42501`.

**Socios**
- **AC-19** — Given el entrenador de A When consulta `members`, con o sin filtro Then obtiene cero filas; con `gym_member_names(A)` obtiene exactamente `id`, nombre y apellidos de los socios activos de A, y de B, cero filas.
- **AC-20** — Given un socio, una persona sin gimnasio y el dueño de B When llaman a `gym_member_names(A)` Then obtienen cero filas, igual que con un gimnasio inexistente o nulo; `anon`, `42501`.
- **AC-21** — Given un socio de A When consulta `members` Then ve solo su ficha, también si está desactivada; al editarla, cero filas.
- **AC-22** — Given la recepción de A When da de alta, edita, desactiva y reactiva un socio Then se acepta.
- **AC-23** — Given el dueño y la recepción de A When fijan `user_id` al dar de alta o lo cambian después, aunque sea a su propia cuenta o a nulo Then falla con `42501`.

**Mover filas y columnas del sistema**
- **AC-24** — Given una persona que es dueña de A y de B When intenta cambiar `gym_id` en una sede, un rol o un socio Then falla con `42501`.
- **AC-25** — Given el dueño de A When indica `id` o `created_at` al crear una sede, un rol o un socio, o los cambia después Then falla con `42501`.
- **AC-26** — Given el dueño de A When actualiza `branches`, `gym_staff` y `members` sin filtro Then solo cambian filas de A.

**Verificación por comando** (la salida se anota en el PR)
- **AC-27** — Given la suite en verde When se borra en local la política `members_select` y se ejecuta la suite Then se pone en rojo; tras `pnpm db:reset`, vuelve a verde.
- **AC-28** — Given la API local y la clave pública When se pide `/rest/v1/branches?select=id,name` Then responde 200; `/rest/v1/branches?select=*` y `/rest/v1/members?select=id` responden con el código `42501`.
- **AC-29** — Given las migraciones aplicadas When se ejecuta `pnpm exec supabase gen types typescript --local | diff - packages/db-types/database.types.ts` Then no hay diferencias.

### Casos de borde
- Entrada vacía o nula: AC-20 para el gimnasio nulo. Alguien del personal que entró con código puede no tener nombre: `gym_staff_names` lo devuelve nulo y la pantalla debe preverlo.
- Alta de un socio cuyo teléfono o email tiene un socio desactivado: sigue dando `23505`. Lo correcto es reactivar esa ficha.
- Sesión sin `sub` o cuenta borrada con sesión válida: cero filas al leer; `42501` al insertar.
- Fallo de permisos: AC-9. Un gimnasio ajeno y uno inexistente dan la misma respuesta.
- Un dueño puede quitar a otro, incluido a quien lo nombró: se deduce de las reglas acordadas.

## Cómo
Dos migraciones, creadas con `pnpm exec supabase migration new`:

1. `desactivacion_y_ultimo_dueno`: no abre ningún acceso.
2. `politicas_rls`: permisos, políticas y las dos RPC.

### Dos barreras
RLS decide **qué filas**; los permisos por columna deciden **qué columnas y operaciones**. Hacen falta las dos: RLS no puede impedir que se cambie solo `user_id`, ni se aplica a `TRUNCATE`.

Primero se retira todo (`revoke all ... from public, anon, authenticated`) en las cinco tablas. Después se concede solo esto, siempre con lista de columnas:

### Permisos

| Tabla | `anon` select | `authenticated` select | `authenticated` insert | `authenticated` update | `authenticated` delete |
|---|---|---|---|---|---|
| `profiles` | — | todas | — | `first_name`, `last_name`, `height_m` | — |
| `gyms` | — | todas | — | `name`, `timezone`, `accepted_currencies` | — |
| `branches` | `id`, `gym_id`, `name`, `address`, `municipality`, `province`, `location`, `opening_hours` | todas | `gym_id`, `name`, `address`, `municipality`, `province`, `location`, `opening_hours`, `is_public` | las de insert sin `gym_id`, más `is_active` | — |
| `gym_staff` | — | todas | `gym_id`, `user_id`, `role`, `branch_id` | `role`, `branch_id` | sí |
| `members` | — | todas | `gym_id`, `first_name`, `last_name`, `phone`, `email` | las de insert sin `gym_id`, más `is_active` | — |

«Todas» se escribe como lista de las columnas actuales: una columna futura nace cerrada. `service_role` no se toca.

### Políticas
`staff` = `{owner,reception,trainer}`. Todas son `to authenticated`, salvo `branches_select_public`, que es `to anon, authenticated`. En las de update, la misma condición va en `using` y en `with check`.

| Política | Operación | Condición |
|---|---|---|
| `profiles_select`, `profiles_update` | select, update | `id = (select auth.uid())` |
| `gyms_select` | select | `is_gym_staff(id, staff) or is_gym_member(id)` |
| `gyms_update` | update | `is_gym_staff(id, '{owner}')` |
| `branches_select_public` | select | `is_public and is_active` |
| `branches_select_gym` | select | `is_gym_staff(gym_id, staff) or (is_active and is_gym_member(gym_id))` |
| `branches_insert`, `branches_update` | insert, update | `is_gym_staff(gym_id, '{owner}')` |
| `gym_staff_select` | select | `user_id = (select auth.uid()) or is_gym_staff(gym_id, '{owner}')` |
| `gym_staff_insert`, `gym_staff_update`, `gym_staff_delete` | insert, update, delete | `is_gym_staff(gym_id, '{owner}')` |
| `members_select` | select | `user_id = (select auth.uid()) or is_gym_staff(gym_id, '{owner,reception}')` |
| `members_insert`, `members_update` | insert, update | `is_gym_staff(gym_id, '{owner,reception}')` |

### Nombres para el entrenador y para el dueño
Dos RPC `language sql`, `stable`, `security definer`, `set search_path = ''`, con parámetros calificados como en la 0.5:

| RPC | Devuelve | Para |
|---|---|---|
| `gym_member_names(gym_id uuid)` | `table (id uuid, first_name text, last_name text)`, solo activos | `staff` |
| `gym_staff_names(gym_id uuid)` | `table (staff_id uuid, user_id uuid, role public.gym_role, branch_id uuid, first_name text, last_name text)` | `{owner}` |

La condición de rol va en el `where`: sin permiso, cero filas. Se retira `EXECUTE` a `public` y a `anon`, porque los permisos por defecto se lo dan, y se concede a `authenticated`.

- **Por qué no una política para el entrenador:** dueño, recepción y entrenador usan el mismo rol de Postgres (`authenticated`). Si el entrenador pudiera leer la fila, podría pedir también el teléfono.
- **Por qué no una vista:** con los permisos de quien consulta tiene el mismo problema; con los de su propietario se salta RLS y, además, hereda permisos de escritura por defecto.
- **Por qué no abrir `profiles` al dueño:** vería la estatura de su personal.
- **`returns table`, nunca `setof members`:** la firma limita las columnas. El `id` no es un dato personal; hará falta para asignar rutinas.

### Último dueño
Función de trigger `enforce_last_owner()` (`plpgsql`, `volatile`, `security definer`, `search_path` vacío, sin `EXECUTE` para `public`, `anon` ni `authenticated`):

```sql
-- Serializa las bajas de dueños del mismo gimnasio.
perform 1 from public.gyms as g where g.id = old.gym_id for no key update;
if not exists (
  select 1 from public.gym_staff as s
  where s.gym_id = old.gym_id and s.role = 'owner'
) then
  raise exception 'El gimnasio debe conservar al menos un dueño' using errcode = '23514';
end if;
return null;
```

Dos triggers `after ... for each row`: en `delete`, cuando `old.role = 'owner'`; en `update`, cuando era dueño y cambia `role` o `gym_id`.

- **`after`, no `before`:** ve el resultado completo de la sentencia (AC-4).
- **El bloqueo** es lo que resuelve AC-5: sin él, cada sesión vería al dueño que la otra está quitando. `for no key update` no frena las altas de socios.
- **`security definer`:** un dueño que se quita a sí mismo ya no vería las demás filas y el trigger fallaría por error.
- El bloqueo funciona con `read committed`, el nivel por defecto. Un proceso del equipo que use `repeatable read` no queda cubierto.
- También afecta al equipo: para cambiar al único dueño, primero se añade al nuevo.
- **Dar de baja un gimnasio entero queda bloqueado, también para el equipo** (comprobado en el prototipo): el gimnasio no se borra mientras tenga personal, y el último dueño no se puede quitar. Tampoco se puede borrar la cuenta de ese dueño. Se acepta en la Fase 0; el procedimiento de baja se define en la Fase 6, con las altas.

### Otras decisiones
- **`is_active boolean`**, como `is_public`. No guarda quién ni cuándo.
- **Desactivar una sede no cambia `is_public`**, para que al reactivarla vuelva como estaba.
- **`is_gym_member` se reemplaza** con `create or replace` y la condición `m.is_active`, repitiendo todos sus atributos. Así toda política futura excluye a los desactivados. La ficha propia se lee por `user_id`, no con esta función.
- **No se cambian los permisos por defecto de `public`:** AC-6 y AC-7 ponen la suite en rojo si una tabla nueva los conserva.

### Tests

| Archivo nuevo | Contenido |
|---|---|
| `018_desactivacion.test.sql` | AC-1, AC-2 |
| `019_ultimo_dueno.test.sql` | AC-3, AC-4 como `postgres` |
| `020_permisos_tablas.test.sql` | AC-6 a AC-8 |
| `021_matriz_rls.test.sql` | AC-9 |
| `022_reglas_rls.test.sql` | AC-10 a AC-26, y AC-3 y AC-4 como dueño |

**Matriz (AC-9).** Resultado esperado: un número son las filas vistas o afectadas; **P** es `42501` con `permission denied for table <tabla>`; **R** es `42501` con `new row violates row-level security policy for table "<tabla>"`. Se compara también el mensaje, para que un test no pase por el motivo equivocado.

| Tabla · operación | Anónimo | Sin gimnasio | Socio A | Recepción A | Entrenador A | Dueño A | Dueño B |
|---|---|---|---|---|---|---|---|
| `profiles` select | P | 1 | 1 | 1 | 1 | 1 | 1 |
| `profiles` insert | P | P | P | P | P | P | P |
| `profiles` update | P | 0 | 1 | 0 | 0 | 0 | 0 |
| `profiles` delete | P | P | P | P | P | P | P |
| `gyms` select | P | 0 | 1 | 1 | 1 | 1 | 1 |
| `gyms` insert | P | P | P | P | P | P | P |
| `gyms` update | P | 0 | 0 | 0 | 0 | 1 | 0 |
| `gyms` delete | P | P | P | P | P | P | P |
| `branches` select | 2 | 2 | 3 | 4 | 4 | 4 | 3 |
| `branches` insert | P | R | R | R | R | 1 | R |
| `branches` update | P | 0 | 0 | 0 | 0 | 1 | 0 |
| `branches` delete | P | P | P | P | P | P | P |
| `gym_staff` select | P | 0 | 0 | 1 | 1 | 3 | 2 |
| `gym_staff` insert | P | R | R | R | R | 1 | R |
| `gym_staff` update | P | 0 | 0 | 0 | 0 | 1 | 0 |
| `gym_staff` delete | P | 0 | 0 | 0 | 0 | 1 | 0 |
| `members` select | P | 0 | 1 | 3 | 0 | 3 | 2 |
| `members` insert | P | R | R | 1 | R | 1 | R |
| `members` update | P | 0 | 0 | 1 | 0 | 1 | 0 |
| `members` delete | P | P | P | P | P | P | P |

Datos de apoyo:
- Sedes: A tiene una publicada, una sin publicar y una publicada pero desactivada; B, una publicada y una sin publicar.
- Personal: A tiene dueño, recepción y entrenador; B, dueño y recepción.
- Socios: A tiene uno vinculado, uno sin vincular y uno desactivado; B, dos sin vincular.

`select` lee la columna `id` de toda la tabla. `insert` crea una fila válida de A. `update` y `delete` apuntan a una fila de A: el perfil y la ficha del socio, el gimnasio, la sede publicada y la fila del entrenador.

Cada combinación se ejecuta con esta función, que cambia de persona, mide y deshace, así el orden no influye:

```sql
create function pg_temp.resultado(rol text, persona uuid, sentencia text) returns text
language plpgsql as $$
declare
  filas bigint;
begin
  perform set_config('request.jwt.claims',
    case when persona is null then '' else json_build_object('sub', persona)::text end, true);
  perform set_config('role', rol, true);
  execute sentencia;
  get diagnostics filas = row_count;
  raise exception using errcode = 'UT001';
exception
  when sqlstate 'UT001' then return filas::text;
  when others then return sqlstate || ' ' || sqlerrm;
end;
$$;
```

El resto sigue el estilo de los tests existentes. `gates.sh db` no resetea la base: `pnpm db:reset` tras cada cambio de migración.

**AC-5, a mano:** con datos confirmados en la base local y dos sesiones de `psql`: `begin` en ambas; la primera borra a un dueño; la segunda borra al otro y queda esperando; `commit` en la primera. La segunda debe fallar con `23514`. Al acabar, `pnpm db:reset`. pgTAP no lo cubre porque usa una sola sesión.

### Tests existentes
Pasan sin tocarlos con el prototipo de este cambio:

| Archivo | Por qué |
|---|---|
| `000`, `010`, `011`, `016` | Trabajan como `postgres`, propietario de las tablas: no le afectan permisos ni políticas |
| `012_branches`, `014_members` | Igual; comprueban las columnas con `set_has`, que admite una más |
| `013_gym_staff` | Nunca quita a un dueño; los borrados que intenta ya fallan antes por las FK |
| `015_rls_activado` | `anon` sigue recibiendo `42501`, ahora por falta de permiso |
| `017_funciones_autorizacion` | Borra las políticas reales y concede `select` antes de crear las suyas; solo quita a una recepción, y todas sus fichas están activas |

Si alguno falla, se reporta; no se modifica.

### Para las tareas siguientes
- **0.7:** `nearby_branches` debe filtrar `is_public and is_active`. Con RLS aplicada, es probable que Postgres no use el índice GIST; conviene valorar `security definer` con ese filtro explícito.
- **0.11:** poder leer el gimnasio no da acceso al panel, porque un socio también lo lee: hay que comprobar el rol en `gym_staff`. El perfil se guarda con `update`, no con `upsert`. La columna que marque el nombre como confirmado necesitará su propio permiso.
- **Fase 1:** añadir personal exige conocer el `user_id`; falta decidir cómo se busca o invita a la persona.

### Comprobado con un prototipo
El 2026-12-22, en la base local y con todo deshecho después (`pnpm db:reset`):
- Las 140 combinaciones de la matriz dan el resultado de la tabla. La función `resultado` deshace bien el cambio de rol.
- Los 238 tests existentes pasan sin modificarlos.
- `is_active` en la política pública no exige permiso a `anon`, y leer esa columna da `42501`.
- Las dos RPC devuelven las filas previstas a cada actor, y `42501` a `anon`.
- Último dueño: con dos sesiones simultáneas, la segunda falla con `23514` y queda un dueño.
- API local con la clave pública: `branches?select=id,name` responde 200; `branches?select=*` y `members?select=id` devuelven el código `42501` (HTTP 401).
- Con la ficha desactivada, el socio ve su ficha y las sedes publicadas, pero no su gimnasio.

El prototipo no sustituye a los tests: cada AC se implementa con TDD.

### Sin comprobar
- **Permisos en remoto:** que allí se retiren igual que en local se ve en la 0.14.
- **API HTTP con sesión iniciada:** se ejercita en la 0.11.
- **Rendimiento con muchos socios:** las funciones se evalúan por fila; no se ha medido.

### Alcance
- Archivos/carpetas permitidos:
  - `supabase/migrations/<timestamp>_desactivacion_y_ultimo_dueno.sql` y `supabase/migrations/<timestamp>_politicas_rls.sql` (nuevos)
  - `supabase/tests/database/018_*` a `022_*`, con los nombres de «Tests» (nuevos)
  - `packages/db-types/database.types.ts` (solo regenerado)
- Archivos/carpetas prohibidos: todo lo demás; en particular las migraciones y los tests existentes, `supabase/config.toml`, `supabase/seed.sql`, `supabase/functions/`, `scripts/`, `.github/`, `.claude/`, `apps/`, `package.json` y `pnpm-lock.yaml`.
- Dependencias nuevas: NO
- Rutas de riesgo alto tocadas: las dos migraciones, por políticas RLS, `grant`/`revoke`, funciones `security definer` y el cambio de `is_gym_member`.

### Datos sensibles
Se abre por primera vez el acceso a nombres, teléfonos y emails de socios, y a la estatura. Teléfono y email solo los ven dueño, recepción y el propio socio; la estatura, solo la persona. Los tests usan datos ficticios (`@example.com`) y terminan en `rollback`; los de AC-5 se eliminan con `pnpm db:reset`.

## Tareas
Van en orden y cada una deja la suite en verde. Hasta T4 no se abre nada; desde ahí, cada tabla se abre junto con sus 28 combinaciones de la matriz y sus permisos en `020`.

| # | Tarea | Criterios | Archivos |
|---|---|---|---|
| T1 | Añadir `is_active` y actualizar `is_gym_member` | AC-1, AC-2 | migración 1, `018`, tipos |
| T2 | Proteger al último dueño | AC-3, AC-4 (como `postgres`), AC-5 | migración 1, `019` |
| T3 | Retirar todos los permisos de las cinco tablas | AC-6, AC-7, base de AC-8 | migración 2, `020` |
| T4 | Preparar la matriz y abrir `profiles` | AC-8 y AC-9 (`profiles`), AC-10, AC-11 | migración 2, `020`, `021`, `022` |
| T5 | Abrir `gyms` | AC-8 y AC-9 (`gyms`), AC-12 | los mismos |
| T6 | Abrir `branches` | AC-8 y AC-9 (`branches`), AC-13 a AC-15; su parte de AC-24 a AC-26 | los mismos |
| T7 | Abrir `gym_staff` y crear `gym_staff_names` | AC-8 y AC-9 (`gym_staff`), AC-16 a AC-18, AC-3 y AC-4 (como dueño); su parte de AC-24 a AC-26 | los mismos y tipos |
| T8 | Abrir `members` y crear `gym_member_names` | AC-8 y AC-9 (`members`), AC-19 a AC-23; su parte de AC-24 a AC-26 | los mismos y tipos |
| T9 | Verificar por comando | AC-27 a AC-29 | ninguno |

**¿Partirla en dos?** Se recomienda una sola spec y un solo PR, con un commit por tarea: la tabla de permisos se revisa mejor entera, y separar las políticas de sus tests dejaría en `main` accesos sin comprobar. Si el PR resulta demasiado grande, el único corte seguro es después de T2, que coincide con la primera migración y no abre ningún acceso.

## Decisiones del humano (2026-12-22)
Se aceptan las cinco recomendaciones. Los puntos marcados con ★ y su número son firmes.

1. **Dirección web del gimnasio:** el dueño no la cambia; lo hace el equipo si lo piden. Sí cambia nombre, zona horaria y monedas.
2. **Socio:** ve los datos de su gimnasio y sus sedes activas, publicadas o no.
3. **Socio desactivado:** deja de contar como socio, no ve los datos de su gimnasio ni las sedes sin publicar, y sale de la lista del entrenador. Sigue viendo su propia ficha, marcada como inactiva. Al reactivarlo, todo vuelve.
4. **Recepción y entrenadores:** cada uno ve solo su propio rol; la lista completa, el dueño.
5. **Visitante sin cuenta:** no ve la tabla de gimnasios. En la 0.7 se decide si la búsqueda de cercanos incluye el nombre.

También se aceptan dos consecuencias: un dueño puede quitar a otro, incluido a quien lo nombró; y un gimnasio con dueño no se puede borrar entero, ni la cuenta de su último dueño, hasta definir las bajas en la Fase 6.

## Definición de terminado
- [ ] Cada AC tiene un test etiquetado que falló antes de implementar (AC-5 y AC-27 a AC-29: salida anotada en el PR). Las denegaciones que ya se cumplen con las tablas cerradas solo protegen de regresiones
- [ ] La matriz tiene al menos 140 aserciones y 0 fallos
- [ ] `pnpm db:reset` y compuertas en verde, con los tests existentes sin modificar
- [ ] Sin cambios fuera de alcance
- [ ] Revisores sin hallazgos bloqueantes; approver: APRUEBA
- [ ] Ok humano antes del PR
