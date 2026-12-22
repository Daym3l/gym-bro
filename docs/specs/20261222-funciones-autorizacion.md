---
id: 20261222-funciones-autorizacion
type: feat
status: approved         # draft → approved (solo lo cambia el humano)
risk: alto
implementer_model: opus
---

# Funciones de autorización `is_gym_staff` e `is_gym_member` (tarea 0.5)

## Qué
Las cinco tablas están cerradas por RLS y sin políticas. Antes de escribirlas (0.6) hace falta una forma única y segura de preguntar «¿quien consulta trabaja en este gimnasio con alguno de estos roles?» y «¿es socio de este gimnasio?».

Al terminar existen dos funciones que responden siempre `true` o `false` sobre la persona de la sesión, y que se pueden usar en las políticas, incluidas las de `gym_staff` y `members`, sin recursión.

**Fuera de alcance:** las políticas RLS y los permisos de las tablas (0.6), los permisos por sede y el estado de la membresía (Fase 1).

### Criterios de aceptación
Salvo que se diga otra cosa, las llamadas se hacen con el rol `authenticated` y el `sub` de la persona en `request.jwt.claims`.

**`is_gym_staff(gym_id, roles)`**
- **AC-1** — Given una persona con un único rol en el gimnasio A When se pregunta por cada uno de los tres roles en A Then da `true` solo para el suyo (3 roles × 3 preguntas).
- **AC-2** — Given una persona que es `owner` y `trainer` en A When se pregunta por `{owner}`, `{trainer}` o `{reception,trainer}` Then da `true`; por `{reception}`, `false`.
- **AC-3** — Given el dueño de B When pregunta por A con los tres roles Then da `false`, y por B da `true`.
- **AC-4** — Given un socio de A sin rol y una persona sin gimnasio When preguntan por A con los tres roles Then da `false`.
- **AC-5** — Given una persona de recepción asignada a una sede de A When pregunta por `{reception}` en A Then da `true`, igual que con `branch_id` nulo.

**`is_gym_member(gym_id)`**
- **AC-6** — Given un socio vinculado de A When pregunta por A Then da `true`, y por B da `false`.
- **AC-7** — Given una persona con un rol en A y sin ficha de socio (un caso por rol) When pregunta por A Then da `false`; con rol y ficha vinculada, da `true`.
- **AC-8** — Given una ficha de A sin vincular con el mismo email que la cuenta When esa persona pregunta por A Then da `false`.

**Entradas nulas y sesión ausente** (se comprueba `false`, no nulo)
- **AC-9** — Given el dueño de A When `roles` es nulo, `{}` o `{null}`, o `gym_id` es nulo Then `is_gym_staff` da `false`; con `{owner,null}` da `true`. Given un socio de A When `gym_id` es nulo Then `is_gym_member` da `false`.
- **AC-10** — Given una consulta sin `sub`, con el rol `anon` y con `authenticated`, y un gimnasio A con staff y con fichas sin vincular When llama a las dos funciones sobre A Then dan `false` sin error.
- **AC-11** — Given una persona de recepción de A con la sesión abierta When se borra su fila de `gym_staff` Then la siguiente llamada da `false`, sin renovar la sesión.

**Uso dentro de políticas**
- **AC-12** — Given una política temporal de `select` en `gym_staff` que llama a `is_gym_staff` con los tres roles When el dueño de A consulta la tabla Then no hay error y ve exactamente las filas de A.
- **AC-13** — Given una política temporal de `select` en `members` que llama a `is_gym_member` When un socio de A consulta la tabla Then no hay error y ve exactamente las fichas de A.
- **AC-14** — Given las dos políticas temporales, sin cláusula `to`, When consulta `anon` Then obtiene cero filas, sin error de permisos.

**Garantías**
- **AC-15** — Given las dos funciones When se consulta el catálogo Then son `security definer`, `stable` y con `search_path` vacío; `anon`, `authenticated` y `service_role` pueden ejecutarlas y `PUBLIC` no tiene permiso propio.
- **AC-16** — Given la migración aplicada When se ejecuta `pnpm exec supabase gen types typescript --local | diff - packages/db-types/database.types.ts` Then no hay diferencias y el archivo incluye las dos funciones. La salida se anota en el PR.

### Casos de borde
- Entrada vacía o nula: AC-9 y AC-10.
- Valor fuera de rango: un rol inexistente (`admin`) lo rechaza el enum con `22P02`. Un gimnasio inexistente da `false`, igual que uno ajeno: la respuesta no revela si existe.
- Fallo de permisos: AC-10 y AC-14.
- Cuenta borrada con la sesión aún válida: la ficha queda sin vínculo y la respuesta es `false`.

## Cómo
Una migración nueva, creada con `pnpm exec supabase migration new funciones_autorizacion`:

```sql
create function public.is_gym_staff(gym_id uuid, roles public.gym_role[])
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.gym_staff as s
    where s.gym_id = is_gym_staff.gym_id
      and s.user_id = auth.uid()
      and s.role = any (is_gym_staff.roles)
  );
$$;
```

`is_gym_member(gym_id uuid)` es igual sobre `public.members`, sin la condición del rol. Después, para cada función: `revoke execute ... from public` y `grant execute ... to anon, authenticated, service_role`.

### Decisiones
- **Parámetros siempre calificados con el nombre de la función.** En una función SQL, si un parámetro y una columna se llaman igual, manda la columna: `where gym_id = gym_id` sería cierto en todas las filas y daría acceso entre gimnasios. Se conservan los nombres de `docs/fase-0.md` porque son los de la RPC; AC-3 y AC-6 detectan el error.
- **`exists` y `=`:** `exists` nunca devuelve nulo. No se usa `is not distinct from`, que sin sesión coincidiría con las fichas de `user_id` nulo (AC-10).
- **Sin parámetro de usuario:** la identidad sale solo de `auth.uid()`. Como las funciones quedan expuestas como RPC, así nadie puede preguntar por otra persona.
- **`roles` nulo o vacío es «ninguno», no «cualquiera»:** ante la duda se deniega. Quien quiera «cualquier rol» pasa los tres.
- **`security definer` evita la recursión:** la función lee las tablas como su propietario, al que no se aplica RLS, y no vuelve a evaluar la política que la llamó.
- **`anon` conserva `EXECUTE`:** las políticas se evalúan con los permisos de quien consulta. Sin él, una política sin `to authenticated` rompería con `42501` la lectura pública de sedes de la 0.6. No expone nada: sin sesión la respuesta siempre es `false`. Los permisos se declaran de forma explícita para no depender de los que da por defecto cada proyecto. Alternativa descartada: quitárselo a `anon` y obligar a que toda política lleve `to authenticated`.
- **Se consulta la tabla, no el JWT:** retirar un rol tiene efecto inmediato (AC-11).
- **`branch_id` no interviene:** la firma acordada es por gimnasio. Ver «Decisiones del humano».
- **Ser staff no hace socio, ni al revés:** cada función mira solo su tabla.

### Tests
Un archivo nuevo, `017_funciones_autorizacion.test.sql`, con el estilo de los existentes (`begin`, `plan`, descripciones en español, `finish`, `rollback`) y la etiqueta `-- AC-n`.

- Los datos se crean como `postgres`; después se cambia de persona con `set local role` y `set_config('request.jwt.claims', ..., true)`. Para AC-10 se vacía ese valor.
- Se compara con `is(..., false, ...)`: un nulo hace fallar el test.
- Los perfiles los crea el trigger de la 0.4.
- Las políticas de AC-12 a AC-14 se crean al final del archivo, junto con el `grant select` de esas tablas a `anon` y `authenticated` que necesita la prueba. El `rollback` deshace todo. Cuando exista la 0.6, sus políticas se sumarían a estas; para que el test siga valiendo sin tocarlo, antes de crear las temporales se borran dentro de la transacción las que haya en `gym_staff` y `members`, recorriendo `pg_policies`.
- `gates.sh db` no resetea la base: hay que ejecutar `pnpm db:reset` tras cada cambio de la migración.
- Los tests existentes no llaman a estas funciones ni enumeran las de `public`: no deberían verse afectados. Si alguno falla, se reporta; no se modifica.

### Sin comprobar
Esta spec se ha escrito leyendo el repo, sin ejecutar nada.
- **`auth.uid()` lee `request.jwt.claims`** y devuelve nulo si está vacío. Es el comportamiento conocido de Supabase; el repo no contiene su código. Lo confirman AC-1 y AC-10.
- **El propietario de las funciones no está sujeto a RLS.** Se espera porque la misma cuenta crea tablas y funciones, y no se usa `force row level security`. Lo confirman AC-12 y AC-13 en local; en remoto, la 0.14.
- **Forma exacta de los tipos generados.** Se espera una entrada por función en `Functions` del esquema `public`. No se corrige a mano.
- **Llamada por la API HTTP.** Los tests llaman desde SQL; ningún criterio prueba el endpoint `/rest/v1/rpc/`.

### Alcance
- Archivos/carpetas permitidos:
  - `supabase/migrations/<timestamp>_funciones_autorizacion.sql` (nuevo)
  - `supabase/tests/database/017_funciones_autorizacion.test.sql` (nuevo)
  - `packages/db-types/database.types.ts` (solo regenerado)
- Archivos/carpetas prohibidos: todo lo demás; en particular las migraciones y los tests existentes, `supabase/config.toml`, `supabase/seed.sql`, `supabase/functions/`, `scripts/`, `.github/`, `.claude/`, `apps/`, `package.json` y `pnpm-lock.yaml`.
- Dependencias nuevas: NO
- Rutas de riesgo alto tocadas: la migración, por las funciones de autorización, `security definer` y `grant`/`revoke`. No crea políticas ni cambia permisos de tablas.

### Datos sensibles
Las funciones leen `gym_staff` y `members` sin RLS, pero solo devuelven un booleano sobre la propia persona. Los tests usan datos ficticios (`@example.com`) y terminan en `rollback`.

## Tareas
Van en orden, porque comparten la migración y el archivo de tests.

| # | Tarea | Criterios | Archivos |
|---|---|---|---|
| T1 | Crear `is_gym_staff` con sus permisos | AC-1 a AC-5, AC-11, AC-12; su parte de AC-9, AC-10, AC-14 y AC-15 | migración, `017_funciones_autorizacion` |
| T2 | Crear `is_gym_member` con sus permisos | AC-6 a AC-8, AC-13; su parte de AC-9, AC-10, AC-14 y AC-15 | migración, `017_funciones_autorizacion` |
| T3 | Regenerar los tipos | AC-16 | `packages/db-types/database.types.ts` |

## Decisiones del humano (2026-12-22)
1. **El personal asignado a una sola sede ve los datos de todo el gimnasio** en la Fase 0, porque `members` no guarda la sede. Si más adelante hace falta limitarlo, se añade otra función con la sede como parámetro, sin cambiar estas.
2. **`anon` conserva `EXECUTE`** sobre las dos funciones: sin sesión siempre recibe `false`.

## Preguntas abiertas
Ninguna.

## Definición de terminado
- [ ] Cada AC tiene un test etiquetado que falló antes de implementar (AC-16: su comando mostró diferencias antes de regenerar)
- [ ] `pnpm db:reset` y compuertas en verde, con los tests existentes sin modificar
- [ ] Sin cambios fuera de alcance
- [ ] Revisores sin hallazgos bloqueantes; approver: APRUEBA
- [ ] Ok humano antes del PR
