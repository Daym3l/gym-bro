---
id: 20261222-gimnasios-cercanos
type: feat
status: approved
risk: alto
implementer_model: opus
---

# Gimnasios cercanos: RPC `nearby_branches` (tarea 0.7)

## Qué
Una persona con cuenta da su posición y un radio, y recibe las sedes publicadas y activas que hay dentro, de la más cercana a la más lejana, con la distancia en km y el nombre del gimnasio.

Además se cierra un hueco de la 0.6: hoy la lista de sedes publicadas se puede leer sin cuenta. Va aparte, en la tarea T4.

**Fuera de alcance:**
- El logo del gimnasio: subirlo y mostrarlo (Fase 1).
- La pantalla de gimnasios cercanos y el perfil público de sede (Fase 6), y el seed (0.8).

### Criterios de aceptación
**Resultado**
- **AC-1** — Given sedes publicadas a distintas distancias When una persona con cuenta llama a `nearby_branches(lat, lng, radius_km)` Then recibe solo las que están dentro del radio, por distancia ascendente.
- **AC-2** — Given la posición (lat 23.13, lng -82.38), una sede 0,1° al oeste y otra 0,1° al norte When busca con radio 12 Then las distancias son `10.24` y `11.07`, en ese orden; con radio 11 solo sale la del oeste.
- **AC-3** — Given una sede en (23.13, -82.38) y otra con las coordenadas invertidas (-82.38, 23.13) When se busca desde cada uno de los dos puntos con radio 1 Then sale solo la de ese punto, con distancia `0.00`, y `latitude` y `longitude` coinciden con las suyas.
- **AC-4** — Given una sede a una distancia real de `d` metros When se busca con un radio 1 m mayor que `d` Then aparece; con uno 1 m menor, no.
- **AC-5** — Given dos sedes en el mismo punto y otras dos cuya distancia solo difiere en 1 m When se busca Then las primeras salen ordenadas por `branch_id` y las otras dos por su distancia real, aunque la redondeada sea igual.
- **AC-6** — Given una sede dentro del radio When aparece Then trae exactamente las columnas de «Resultado», con el nombre de su gimnasio, también para quien no pertenece a él.

**Privacidad y permisos**
- **AC-7** — Given, dentro del radio, una sede sin publicar, una publicada pero desactivada y, además, una sin ubicación When buscan el dueño, la recepción, el entrenador y un socio de ese gimnasio, una persona sin gimnasio y el dueño de otro Then ninguno ve esas sedes y todos reciben el mismo resultado.
- **AC-8** — Given `anon` When llama a la función Then falla con `42501`; `PUBLIC` tampoco tiene `EXECUTE` y `authenticated` sí.
- **AC-9** — Given la función creada When se consulta el catálogo Then es `security definer`, `stable` y con `search_path` vacío.

**Validación**
- **AC-10** — Given un valor no válido When se llama a la función Then falla con `22023` y el mensaje de ese parámetro:

| Parámetro | No válido |
|---|---|
| `lat` | nulo, `NaN`, `±Infinity`, -90.1, 90.1 |
| `lng` | nulo, `NaN`, `±Infinity`, -180.1, 180.1 |
| `radius_km` | nulo, `NaN`, `±Infinity`, 0, -1, 100.1 |

- **AC-11** — Given los límites exactos (lat ±90, lng ±180, radio 100) When se llama a la función Then no falla.
- **AC-12** — Given 101 sedes publicadas dentro del radio When se busca Then devuelve las 100 más cercanas.

**Rendimiento**
- **AC-13** — Given 1 000 sedes publicadas repartidas por Cuba y `analyze` hecho When se llama 10 veces a la función con posiciones distintas y radio 30 Then `branches_location_idx` suma al menos 10 recorridos, `branches` ninguno secuencial, y cada resultado trae las mismas sedes que una comparación directa con `ST_Distance`. No se fuerza el planificador.
- **AC-14** (por comando) — Given las mismas 1 000 sedes en local When se captura con `auto_explain` el plan de dentro de la función Then aparece `branches_location_idx` y el `Execution Time` de `EXPLAIN ANALYZE` de la llamada es < 50 ms.

**Sedes solo con cuenta** (T4)
- **AC-15** — Given `anon` When lee cualquier columna de `branches` Then falla con `42501`; no tiene ningún permiso sobre la tabla.
- **AC-16** — Given la política `branches_select_public` When se consulta el catálogo Then se aplica solo a `authenticated`; lo que ve cada persona con cuenta no cambia.

**API y tipos** (por comando)
- **AC-17** — Given la API local y la clave pública sin sesión When se hace `POST /rest/v1/rpc/nearby_branches` Then responde con el código `42501`; con T4, `GET /rest/v1/branches?select=id,name` también.
- **AC-18** — Given las migraciones aplicadas When se ejecuta `pnpm exec supabase gen types typescript --local | diff - packages/db-types/database.types.ts` Then no hay diferencias.

### Casos de borde
- Entrada vacía o nula: AC-10. Nadie cerca: cero filas, sin error.
- Valor fuera de rango: AC-10. El radio excesivo da error; no se recorta en silencio.
- Cliente que intercambia lat y lng: para La Habana, (-82.38, 23.13) es un punto válido en la Antártida. La función no puede detectarlo; devuelve cero filas. Los clientes deben llamar con parámetros por nombre.
- Sede sin ubicación: no puede estar publicada (`branches_public_has_location`) y tampoco cumple `ST_DWithin`.
- Fallo de permisos: AC-8. Una cuenta borrada con la sesión aún válida ve las sedes publicadas, igual que hoy en la tabla.

## Cómo
Dos migraciones, creadas con `pnpm exec supabase migration new`: `nearby_branches` (T1 y T2) y `cerrar_sedes_a_anon` (T4). Las migraciones fusionadas no se editan.

### Resultado
`public.nearby_branches(lat double precision, lng double precision, radius_km double precision)`, sin valores por defecto, devuelve:

| Columna | Tipo | Origen |
|---|---|---|
| `branch_id`, `gym_id` | `uuid` | `branches` |
| `gym_name` | `text` | `gyms.name`; nada más de `gyms` |
| `branch_name`, `address`, `municipality`, `province`, `opening_hours` | `text` | `branches` |
| `latitude`, `longitude` | `double precision` | `ST_Y` y `ST_X` de `location` |
| `distance_km` | `numeric` | metros / 1000, con 2 decimales |

Salvo `gym_name`, son datos que ya puede leer cualquier persona con cuenta. Las coordenadas van en dos columnas porque los clientes no entienden el tipo `geography` (sale como `unknown` en los tipos) y el mapa las necesita.

### Función
```sql
create function public.nearby_branches(lat double precision, lng double precision, radius_km double precision)
returns table (/* columnas de «Resultado», en ese orden */)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  punto extensions.geography;
begin
  -- between y las comparaciones rechazan también NaN: en Postgres es mayor que cualquier número.
  if nearby_branches.lat is null or not (nearby_branches.lat between -90 and 90) then
    raise exception 'La latitud debe estar entre -90 y 90' using errcode = '22023';
  end if;
  -- igual con lng (-180 a 180): 'La longitud debe estar entre -180 y 180'
  -- y con radius_km (> 0 y <= 100): 'El radio debe ser mayor que 0 y de 100 km como máximo'

  -- PostGIS recibe primero la longitud.
  punto := extensions.st_makepoint(nearby_branches.lng, nearby_branches.lat)::extensions.geography;

  return query
  select b.id, b.gym_id, g.name, b.name, b.address, b.municipality, b.province, b.opening_hours,
    extensions.st_y(b.location::extensions.geometry), extensions.st_x(b.location::extensions.geometry),
    round((d.metros / 1000)::numeric, 2)
  from public.branches as b
  join public.gyms as g on g.id = b.gym_id
  cross join lateral (select extensions.st_distance(b.location, punto) as metros) as d
  where b.is_public and b.is_active
    and extensions.st_dwithin(b.location, punto, nearby_branches.radius_km * 1000)
  order by d.metros, b.id
  limit 100;
end;
$$;
revoke execute on function public.nearby_branches(double precision, double precision, double precision) from public, anon;
grant execute on function public.nearby_branches(double precision, double precision, double precision) to authenticated;
```

### Decisiones
- **`security definer`, no `invoker`:**
  - Quien no es del gimnasio no puede leer `gyms`, así que no obtendría el nombre.
  - Con RLS, las políticas se evalúan antes que las funciones que no son `leakproof`, como las de PostGIS, y eso impediría usar el índice GIST.
  - A cambio, la función se salta RLS: el filtro `is_public and is_active` es la única barrera y lo cubre AC-7.
- **`plpgsql`, no `sql`:** hay que lanzar errores de validación.
- **Sin inlining, y no importa:** tanto `security definer` como `set search_path` impiden integrar una función SQL en la consulta que la llama. La consulta interior se planifica por separado y puede usar el índice, porque compara la columna con parámetros. Las consecuencias son dos: un filtro o límite del cliente se aplica después de calcular todo, y el `EXPLAIN` de la llamada solo muestra `Function Scan`.
- **`search_path` vacío:** PostGIS está en `extensions`; se califican tipos y funciones. No se escriben operadores de PostGIS: `ST_DWithin` añade por dentro el que usa el índice.
- **Distancia sobre el elipsoide**, la opción por defecto de `ST_DWithin` y `ST_Distance`. Ambas trabajan en metros. El borde del radio está incluido; se prueba a ±1 m porque la igualdad exacta depende de decimales.
- **Se ordena por la distancia sin redondear** y se desempata por `id`. Dos decimales son 10 m.
- **Los mensajes de error no repiten los valores recibidos**, para que la posición no acabe en el registro de errores.
- **Radio máximo 100 km y 100 resultados**: el radio cubre una provincia y sus vecinas; el tope evita descargar toda la tabla de una vez y respuestas pesadas con mala conexión. Al recortar, quedan las más cercanas.

### La ubicación de la persona
La función no escribe nada. Puede quedar copia fuera de la base según cómo se llame:

- **`GET`** pone `lat` y `lng` en la dirección, que los servidores intermedios suelen registrar. Como la función es `stable`, PostgREST lo admite.
- **`POST`** los envía en el cuerpo. Es lo que hacen por defecto las bibliotecas de Supabase, y es **obligatorio** en web y móvil: nunca la opción `get`.

Marcarla `volatile` para desalentar `GET` sería declarar algo falso y no garantiza que se rechace. El registro de consultas lentas de Postgres también puede guardar parámetros: se revisa en la 0.14.

### Cerrar las sedes a quien no tiene cuenta (T4)
```sql
-- Hace falta una cuenta para entrar a la app: nadie sin sesión lee sedes.
revoke all on public.branches from anon;
alter policy branches_select_public on public.branches to authenticated;
```
`revoke all` sobre la tabla retira también los permisos por columna. La función no depende de este cambio.

**Tests fusionados que cambian.** Es un cambio de requisito, no un arreglo para que pasen: la 0.6 pedía que el visitante sin cuenta viera las sedes publicadas (sus AC-8, AC-9, AC-13, AC-14 y AC-28) y ahora no existe ese visitante. AGENTS.md prohíbe modificar tests para que pasen, y el humano lo ha autorizado expresamente, solo para estas seis aserciones:

| Archivo | Aserción actual | Pasa a |
|---|---|---|
| `020_permisos_tablas` | `('branches', 'select', 'anon', '{id,gym_id,name,address,municipality,province,location,opening_hours}')` | `'{}'` |
| `021_matriz_rls` | `('branches', 'select', '{2,2,3,4,4,4,3}', ...)`: el anónimo ve 2 | `'{P,2,3,4,4,4,3}'`: solo cambia el anónimo |
| `022_reglas_rls`, AC-13 | «anon ve exactamente las sedes publicadas y activas»: `Sede A1 · Sede B1` | Espera `42501 permission denied for table branches`; la descripción pasa a «anon no ve ninguna sede» |
| `022_reglas_rls`, AC-13 | «anon puede leer todas las columnas públicas»: `2` | Espera el mismo error; la descripción pasa a «anon no puede leer las columnas que antes eran públicas» |
| `022_reglas_rls`, AC-14 | Sede desactivada: `('anónimo', 'Sede B1')` | `('sin gimnasio', 'Sede B1')` |
| `022_reglas_rls`, AC-14 | Sede reactivada: `('anónimo', 'Sede A1 · Sede B1')` | `('sin gimnasio', 'Sede A1 · Sede B1')` |

En las dos últimas cambia la persona y no el resultado, para seguir probando que al desactivar una sede deja de verse desde fuera. Ningún `plan()` cambia y no se borra ninguna aserción. El resto de tests debe pasar intacto; si falla otro, se reporta. La spec de la 0.6 queda como registro histórico.

### Tests

| Archivo nuevo | Contenido |
|---|---|
| `023_gimnasios_cercanos.test.sql` | AC-1 a AC-11 |
| `024_gimnasios_cercanos_indice.test.sql` | AC-12, AC-13 |
| `025_sedes_sin_cuenta.test.sql` | AC-15, AC-16 |

Siguen el estilo de `022`: datos ficticios, cambio de persona con `request.jwt.claims` y `role`, y `rollback`.

**Coordenadas.** Las dos distancias de AC-2 están calculadas a mano con el elipsoide WGS84 (0,1° de longitud en La Habana mide menos que 0,1° de latitud). Con los ejes cambiados no saldrían. Si la primera ejecución no da `10.24` y `11.07`, se investiga; no se copia el resultado al test.

**Índice sin medir tiempo (AC-13).** Desde pgTAP no se ve el plan interior, pero Postgres cuenta los recorridos de la transacción en curso:

```sql
pg_stat_get_xact_numscans('public.branches_location_idx'::regclass)  -- por índice
pg_stat_get_xact_numscans('public.branches'::regclass)               -- recorridos secuenciales
```

Se compara antes y después de llamar a la función.
- Los datos van en rejilla con `generate_series` (40 × 25 puntos: longitudes desde -84.5 cada 0.25, latitudes desde 20 cada 0.13), sin azar.
- Las búsquedas parten de alrededores de (22, -80): cada una alcanza en torno al 1 % de las sedes.
- Los argumentos deben cambiar en cada llamada; si no, Postgres puede ejecutar la función una sola vez. Diez llamadas en la misma sesión cubren también el plan genérico, que puede aparecer a partir de la sexta.
- La comparación directa con `ST_Distance` se hace fuera de la ventana de conteo.

Con pocas filas, o con un radio que lo abarca casi todo, un recorrido secuencial es una elección correcta del planificador. Por eso se prueba con 1 000 sedes y búsqueda selectiva, y nunca con `enable_seqscan = off`, que demostraría que el índice puede usarse, no que se usa.

Este test pasará en cuanto la función sea correcta, porque el índice ya existe. Para demostrar que detecta el fallo, se borra el índice en local, se comprueba el rojo, se ejecuta `pnpm db:reset` y se anota en el PR.

**Tiempo (AC-14).** Por comando, fuera de la suite, para que no falle según la carga de la máquina. En una sesión de `psql` de la base local, como superusuario (contenedor `supabase_db_gym-bro`, usuario `supabase_admin`):

```sql
begin;
-- insertar el gimnasio y las 1 000 sedes de AC-13
analyze public.branches;
load 'auto_explain';
set local auto_explain.log_min_duration = 0;
set local auto_explain.log_nested_statements = on;
set local auto_explain.log_analyze = on;
set local client_min_messages = log;
set local role authenticated;
explain analyze select * from public.nearby_branches(22, -80, 30);
rollback;
```

Se anotan en el PR el plan interior y el `Execution Time` de la primera llamada y de cinco más, repetidas sin `auto_explain`. Todas deben quedar por debajo de 50 ms. También se anota, sin exigir índice, el tiempo con las 1 000 sedes dentro del radio, que es el peor caso.

### Para las tareas siguientes
- **0.8:** los tests fusionados cuentan filas de tablas enteras (por ejemplo, `021`) y los nuevos esperan resultados exactos. `db reset` carga el seed, así que sus sedes, personal y socios los pondrían en rojo. Hay que resolverlo en esa spec.
- **0.14:** comprobar en staging que `anon` no puede ejecutar la función y qué guardan los registros.
- **Fase 1, logo del gimnasio:** subirlo desde el panel exige Storage, sus políticas, formato, tamaño y una columna en `gyms`. Entonces se añade al resultado de `nearby_branches`.
  - `create or replace` no puede cambiar las columnas que devuelve una función. Hace falta una migración con `drop function` y `create function` en la misma transacción.
  - Al borrarla se pierden sus permisos: hay que repetir el `revoke` a `public` y `anon` y el `grant` a `authenticated`. AC-8 lo detecta si se olvida.
  - También se actualizan AC-6 y los tipos. Es un cambio pequeño y, si la columna nueva va al final y admite nulos, no rompe a los clientes que leen por nombre.
- **Fase 6:** el horario está en la hora local del gimnasio y la función no devuelve la zona horaria. Si la pantalla muestra «abierto ahora», habrá que añadirla. Si el perfil público de sede debe verse sin cuenta, se abrirá entonces solo lo necesario.

### Comprobado con un prototipo
El 2026-12-22, en la base local y con todo deshecho después (`pnpm db:reset`):
- AC-2 y AC-3: las distancias son `10.24` y `11.07`, y los ejes no se confunden.
- AC-10: 14 valores no válidos dan `22023` con su mensaje. Los límites exactos no fallan.
- AC-12: con 1 000 sedes dentro del radio devuelve 100.
- AC-13: 10 llamadas suman 10 recorridos de `branches_location_idx` y ninguno secuencial, con los mismos recuentos que la comparación directa.
- AC-14: `auto_explain` se carga como `supabase_admin` y muestra el índice. La primera llamada tarda unos 7 ms y las siguientes, menos de 1 ms; con las 1 000 sedes dentro del radio, unos 2 ms.
- AC-17: sin sesión, la función y la tabla responden `42501` (HTTP 401).
- T4: fallan exactamente las seis aserciones listadas. Sin T4, los 608 tests pasan sin cambios.

**Medir con la base recién reseteada:** las filas de una transacción deshecha siguen en el índice hasta que se limpia, y el plan muestra candidatas de más.

El prototipo no sustituye a los tests: cada AC se implementa con TDD.

### Sin comprobar
- La llamada por HTTP con sesión iniciada, incluido el código HTTP de los errores `22023`: se ejercita al construir los clientes.
- Qué registran los servidores de Supabase en remoto (0.14).

### Alcance
- Archivos/carpetas permitidos:
  - `supabase/migrations/<timestamp>_nearby_branches.sql` (nuevo)
  - `supabase/tests/database/023_gimnasios_cercanos.test.sql` y `024_gimnasios_cercanos_indice.test.sql` (nuevos)
  - `packages/db-types/database.types.ts` (solo regenerado)
  - Solo con T4: `supabase/migrations/<timestamp>_cerrar_sedes_a_anon.sql` y `supabase/tests/database/025_sedes_sin_cuenta.test.sql` (nuevos), y las seis aserciones listadas de `020`, `021` y `022`
- Archivos/carpetas prohibidos: todo lo demás; en particular las migraciones existentes, los demás tests, `README.md`, `supabase/config.toml`, `supabase/seed.sql`, `supabase/functions/`, `scripts/`, `.github/`, `.claude/`, `apps/`, `package.json` y `pnpm-lock.yaml`.
- Dependencias nuevas: NO
- Rutas de riesgo alto tocadas: las dos migraciones, por la función `security definer`, `grant`/`revoke` y el cambio de una política RLS.

### Datos sensibles
La posición de la persona: se usa solo como parámetro, no se guarda y no aparece en los errores (ver «La ubicación de la persona»). El resultado solo contiene datos de sedes publicadas y el nombre de su gimnasio. Los tests usan datos ficticios.

## Tareas
Van en orden y cada una deja la suite en verde. `pnpm db:reset` tras cada cambio de migración.

| # | Tarea | Criterios | Archivos |
|---|---|---|---|
| T1 | Crear la función: resultado, privacidad y permisos | AC-1 a AC-9 | migración `nearby_branches`, `023`, tipos |
| T2 | Validar parámetros y limitar radio y resultados | AC-10 a AC-12 | migración `nearby_branches`, `023`, `024` |
| T3 | Probar el uso del índice y medir el tiempo | AC-13, AC-14 | `024` |
| T4 | Cerrar las sedes a quien no tiene cuenta | AC-15, AC-16 | migración `cerrar_sedes_a_anon`, `020`, `021`, `022`, `025` |
| T5 | Verificar por comando la API y los tipos | AC-17, AC-18 | ninguno |

## Decisiones del humano (2026-12-22)
1. **Hace falta una cuenta para entrar a la app.** Solo las personas con sesión ejecutan `nearby_branches`.
2. **El resultado incluye el nombre del gimnasio.**
3. **El logo se mostrará si el gimnasio lo tiene, y se podrá subir.** Va en la Fase 1, con el panel; esta tarea sale sin logo.
4. **La lista de sedes se cierra a quien no tiene cuenta (T4).** El humano autoriza cambiar las seis aserciones listadas de `020`, `021` y `022`, y ninguna otra.
5. **Límites:** radio máximo de 100 km y las 100 sedes más cercanas.

## Definición de terminado
- [ ] Cada AC tiene un test etiquetado que falló antes de implementar (AC-13: rojo demostrado sin el índice; AC-14, AC-17 y AC-18: salida anotada en el PR)
- [ ] `pnpm db:reset` y compuertas en verde
- [ ] Ningún test fusionado cambia, salvo las seis aserciones autorizadas
- [ ] Sin cambios fuera de alcance
- [ ] Revisores sin hallazgos bloqueantes; approver: APRUEBA
- [ ] Ok humano antes del PR
