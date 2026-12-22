---
id: 20261222-perfil-automatico
type: feat
status: approved         # draft → approved (solo lo cambia el humano)
risk: alto
implementer_model: opus
---

# Perfil automático al registrarse (tarea 0.4)

## Qué
Hoy, al crear una cuenta en `auth.users`, no se crea su fila en `profiles`. Sin ella, la persona no puede ser staff ni socia vinculada, porque `gym_staff.user_id` y `members.user_id` apuntan a `profiles`.

Al terminar, toda cuenta nueva tiene su perfil desde el primer momento, entre con Google o con código por email. Si Google envía el nombre, el perfil ya lo trae.

**Fuera de alcance:** funciones de autorización (0.5), políticas RLS (0.6), configuración de Google y del email (0.10), y pantallas para completar o editar el perfil.

### Criterios de aceptación

**Creación del perfil**
- **AC-1** — Given una cuenta nueva sin metadatos (`raw_user_meta_data` nulo o `{}`), como la del código por email, When se inserta en `auth.users` Then existe exactamente un perfil con el mismo `id`, y con nombre, apellidos y estatura nulos.
- **AC-2** — Given varias cuentas insertadas en una sola sentencia When termina Then cada una tiene su perfil con su propio nombre.

**Nombre**
- **AC-3** — Given metadatos con `full_name` `Ana Pérez López` y sin `given_name` When se crea la cuenta Then `first_name` es `Ana Pérez López` y `last_name` es nulo. Si solo viene `name`, el resultado es el mismo; si vienen los dos, manda `full_name`.
- **AC-4** — Given metadatos con `given_name` `Ana`, `family_name` `Pérez López` y `full_name` When se crea la cuenta Then `first_name` es `Ana` y `last_name` es `Pérez López`. Con `given_name` y sin `family_name`, `last_name` es nulo.

**Datos no confiables**
- **AC-5** — Given un nombre vacío, de solo espacios o que no es texto (número, objeto, lista, nulo), o metadatos que no son un objeto (`[]`, `"texto"`), When se crea la cuenta Then no falla y ese dato se trata como ausente: se usa la siguiente clave válida o queda nulo.
- **AC-6** — Given un `full_name` con espacios, tabuladores o saltos de línea sobrantes When se crea la cuenta Then se guarda con espacios simples y sin espacios en los extremos; uno de 10 000 caracteres se guarda recortado a 100.
- **AC-7** — Given metadatos con `id`, `height_m`, `role` y `gym_id` When se crea la cuenta Then el perfil conserva el `id` de la cuenta, `height_m` queda nulo y no se crea ninguna fila en `gym_staff` ni en `members`.
- **AC-8** — Given una cuenta con el mismo email que un socio sin vincular When se crea Then `members.user_id` de ese socio sigue nulo.

**Garantías**
- **AC-9** — Given una cuenta ya creada cuyo perfil tiene nombre When cambia `raw_user_meta_data` Then el perfil no cambia.
- **AC-10** — Given que no se puede crear el perfil When se inserta la cuenta Then la inserción falla con el error original y no queda una cuenta sin perfil.
- **AC-11** — Given la función del trigger When se consulta el catálogo Then es `security definer`, `volatile` y con `search_path` vacío, y ni `anon` ni `authenticated` tienen permiso de ejecución.

**Verificación por comando** (la salida se anota en el PR)
- **AC-12** — Given Supabase local recién reseteado When se registra `prueba@example.com` por la API de Auth local (`POST /auth/v1/otp` con `create_user: true` y `data.full_name`) Then responde sin error y existe su perfil con ese nombre.
- **AC-13** — Given la migración aplicada When se ejecuta `pnpm exec supabase gen types typescript --local | diff - packages/db-types/database.types.ts` Then no hay diferencias.

### Casos de borde
- Entrada vacía o nula: AC-1 y AC-5.
- Valor fuera de rango: AC-6.
- Fallo de permisos o de la base: AC-10.
- Quien entra primero con código y después con Google usando el mismo email: la cuenta ya existe, el trigger no se ejecuta y el perfil sigue sin nombre hasta que la persona lo complete.
- Borrado de la cuenta: ya lo resuelve `profiles_id_fkey` (`on delete cascade`).
- Cuentas anteriores a la migración: no se rellenan. El proyecto de staging se crea en la 0.14 y en local basta con `pnpm db:reset`.

## Cómo
Una migración nueva, creada con `pnpm exec supabase migration new perfil_automatico`, con:

1. La función `public.handle_new_user()` (`returns trigger`, `plpgsql`, `volatile`, `security definer`, `set search_path = ''`), que hace un único `insert into public.profiles (id, first_name, last_name)`.
2. `revoke execute` de esa función a `public`, `anon` y `authenticated`.
3. El trigger `on_auth_user_created`, `after insert on auth.users for each row`.

### Regla del nombre
1. Solo se leen `given_name`, `family_name`, `full_name` y `name` de `new.raw_user_meta_data`, y solo si su valor JSON es de tipo texto (`jsonb_typeof = 'string'`).
2. Cada valor se normaliza: los espacios seguidos (`\s+`) pasan a uno, se quitan los de los extremos, se recorta a 100 caracteres y, si queda vacío, cuenta como nulo.
3. Con `given_name`: `first_name = given_name` y `last_name = family_name`. Sin él: `first_name` es `full_name` o, en su defecto, `name`, y `last_name` queda nulo.

### Decisiones
- **`after insert`, no `before`:** el perfil referencia a `auth.users`, así que la cuenta debe existir antes.
- **`security definer`:** quien inserta en `auth.users` es el servicio de Auth, que no debe necesitar permisos sobre `profiles`.
- **Sin partir el nombre completo:** `María del Carmen Pérez López` no se puede dividir de forma fiable. Ver decisión 1.
- **Sin capturar errores:** ocultar un fallo dejaría cuentas sin perfil que fallarían más tarde, al vincularlas. El riesgo de bloquear registros se reduce porque la función trata como ausente todo dato inválido. Ver decisión 2.
- **Sin `on conflict`:** una cuenta nueva no puede tener ya un perfil, por la FK. Si ocurriera, debe verse.
- **Solo al insertar:** sincronizar en cada cambio de metadatos pisaría lo que la persona corrija en su perfil.
- **El email no se usa** ni para deducir el nombre ni para vincular socios: `AGENTS.md` prohíbe la vinculación automática.
- **Los 100 caracteres** son un límite técnico defensivo de este trigger, no una regla de `profiles`.

### Tests
Un archivo nuevo, `016_perfil_automatico.test.sql`, con el estilo de los existentes (`begin`, `plan`, descripciones en español, `finish`, `rollback`) y la etiqueta `-- AC-n`.

- AC-10 se prueba al final del archivo: se añade a `profiles` una constraint `check (false) not valid`, se comprueba con `throws_ok` que insertar la cuenta da `23514`, y que la cuenta no existe. El `rollback` deshace la constraint.
- AC-12 es la única prueba con el rol real del servicio de Auth; pgTAP inserta como `postgres`. Se usa la clave pública local de `supabase status`, sin copiarla en el PR. Al acabar, `pnpm db:reset`.
- `gates.sh db` no resetea la base: hay que ejecutar `pnpm db:reset` tras cada cambio de la migración.

### Tests existentes
Revisados leyendo el código, sin ejecutarlos con el trigger. Todos deberían seguir pasando sin cambios:

| Archivo | Efecto del trigger |
|---|---|
| `000_postgis`, `010_gyms`, `012_branches` | Ninguno: no insertan en `auth.users` |
| `011_profiles` | El perfil ya existe y el `insert` usa `on conflict (id) do nothing`. Sus cuentas no traen metadatos, así que el nombre sigue nulo. El duplicado sigue dando `23505`, el `id` sin cuenta `23503` y el borrado sigue en cascada |
| `013_gym_staff` | Perfiles con `on conflict`; sigue habiendo un perfil por cuenta y el borrado bloqueado no cambia |
| `014_members` | Perfiles con `on conflict`; ninguna ficha se vincula sola y el borrado sigue dejando `user_id` nulo |
| `015_rls_activado` | El perfil de Luis, que `anon` intenta insertar, ya existirá. Permisos y RLS se comprueban antes que la clave única, así que sigue dando `42501`; si `anon` pudiera insertar, daría `23505` y el test fallaría igualmente |

Si alguno falla, se reporta; no se modifica.

### Sin comprobar
- **Claves que envía Google.** El repo no lo muestra. Hasta donde se sabe, Supabase Auth guarda `full_name` y `name`, y normalmente no `given_name` ni `family_name`; por eso AC-3 es el caso esperado y AC-4 cubre el otro. Se confirma con una cuenta real en la 0.10.
- **Trigger sobre `auth.users` en un proyecto remoto.** El privilegio `TRIGGER` de `postgres` solo se ha comprobado en local. Se confirma en la 0.14.
- **Tipos sin cambios.** Se espera que el generador omita las funciones de trigger; lo decide AC-13. Si aparecen diferencias, se detiene y se reporta.

### Alcance
- Archivos/carpetas permitidos:
  - `supabase/migrations/<timestamp>_perfil_automatico.sql` (nuevo)
  - `supabase/tests/database/016_perfil_automatico.test.sql` (nuevo)
  - Ya modificado junto con esta spec, el implementer no lo toca: `docs/fase-0.md` (pantalla del nombre en 0.11 y 0.12)
- Archivos/carpetas prohibidos: todo lo demás; en particular las migraciones y los tests existentes, `supabase/config.toml`, `supabase/seed.sql`, `supabase/functions/`, `packages/`, `scripts/`, `.github/`, `.claude/`, `apps/`, `package.json` y `pnpm-lock.yaml`.
- Dependencias nuevas: NO
- Rutas de riesgo alto tocadas: la migración, por el trigger sobre `auth.users`, la función `security definer` y el `revoke`. No crea ni cambia políticas RLS.

### Datos sensibles
Se copia el nombre de la persona de `auth.users` a `profiles`, que sigue cerrada por RLS y sin políticas hasta la 0.6. No se copian el email, la foto ni otros metadatos. Los tests usan datos ficticios (`@example.com`) y terminan en `rollback`.

`raw_user_meta_data` lo puede escribir el propio usuario al registrarse: solo sirve como nombre visible, nunca para permisos.

## Tareas
Van en orden, porque comparten la migración.

| # | Tarea | Criterios | Archivos |
|---|---|---|---|
| T1 | Crear la función, el `revoke` y el trigger, con el perfil solo con `id` | AC-1, AC-7 a AC-11 | migración, `016_perfil_automatico` |
| T2 | Rellenar el nombre según la regla | AC-2 a AC-6 | migración, `016_perfil_automatico` |
| T3 | Verificar con el Auth local y comprobar los tipos | AC-12, AC-13 | ninguno |

## Decisiones del humano (2026-12-22)
1. **Nombre completo de Google:** se guarda entero en `first_name`, con `last_name` nulo, hasta que la persona lo corrija (AC-3).
2. **Si no se puede crear el perfil, el registro se bloquea** (AC-10).
3. La pantalla que pide el nombre se hace en la 0.11 y la 0.12.

## Preguntas abiertas
Ninguna.

## Definición de terminado
- [ ] Cada AC tiene un test etiquetado que falló antes de implementar (AC-12 y AC-13: salida del comando anotada en el PR). Los que ya se cumplen sin el trigger (AC-8 y AC-13) solo protegen de regresiones
- [ ] `pnpm db:reset` y compuertas en verde, con los tests existentes sin modificar
- [ ] Sin cambios fuera de alcance
- [ ] Revisores sin hallazgos bloqueantes; approver: APRUEBA
- [ ] Ok humano antes del PR
