begin;
truncate auth.users, public.gyms cascade; -- Parte sin el seed; el rollback final lo restaura.
select plan(49);

insert into auth.users (id, email) values
  ('00000000-0000-4000-8000-000000000001', 'ana@example.com'),
  ('00000000-0000-4000-8000-000000000002', 'luis@example.com'),
  ('00000000-0000-4000-8000-000000000003', 'eva@example.com'),
  ('00000000-0000-4000-8000-000000000004', 'pablo@example.com'),
  ('00000000-0000-4000-8000-000000000005', 'irene@example.com'),
  ('00000000-0000-4000-8000-000000000006', 'marta@example.com');
insert into public.gyms (id, name, slug, accepted_currencies) values
  ('00000000-0000-4000-8000-00000000000a', 'Gimnasio A', 'gimnasio-a', '{CUP}'),
  ('00000000-0000-4000-8000-00000000000b', 'Gimnasio B', 'gimnasio-b', '{CUP}');
insert into public.gym_staff (gym_id, user_id, role) values
  ('00000000-0000-4000-8000-00000000000a', '00000000-0000-4000-8000-000000000001', 'owner'),
  ('00000000-0000-4000-8000-00000000000a', '00000000-0000-4000-8000-000000000002', 'reception'),
  ('00000000-0000-4000-8000-00000000000a', '00000000-0000-4000-8000-000000000003', 'trainer'),
  ('00000000-0000-4000-8000-00000000000b', '00000000-0000-4000-8000-000000000006', 'owner');
insert into public.members (gym_id, user_id, first_name, last_name, email) values
  ('00000000-0000-4000-8000-00000000000a', '00000000-0000-4000-8000-000000000004',
   'Pablo', 'Mora', 'pablo@example.com');

create temp table personas (nombre text primary key, rol text, id uuid);
insert into personas values
  ('anónimo', 'anon', null),
  ('dueño A', 'authenticated', '00000000-0000-4000-8000-000000000001'),
  ('recepción A', 'authenticated', '00000000-0000-4000-8000-000000000002'),
  ('entrenador A', 'authenticated', '00000000-0000-4000-8000-000000000003'),
  ('socio A', 'authenticated', '00000000-0000-4000-8000-000000000004'),
  ('sin gimnasio', 'authenticated', '00000000-0000-4000-8000-000000000005'),
  ('dueño B', 'authenticated', '00000000-0000-4000-8000-000000000006');

-- Lo que recibe esa persona, en el orden en que lo devuelve la función, o el error.
-- valor es la expresión que se muestra de cada fila r.
create function pg_temp.buscar(
  quien text, lat double precision, lng double precision, radio double precision, valor text default 'r.branch_name'
) returns text language plpgsql as $$
declare
  p record;
  visto text;
begin
  select * into strict p from personas where nombre = quien;
  perform set_config('request.jwt.claims',
    case when p.id is null then '' else json_build_object('sub', p.id)::text end, true);
  perform set_config('role', p.rol, true);
  execute format(
    'select coalesce(string_agg(%s, '' · '' order by r.ordinality), ''cero filas'')
     from public.nearby_branches(lat => $1, lng => $2, radius_km => $3) with ordinality as r',
    valor
  ) into visto using lat, lng, radio;
  perform set_config('role', 'none', true);
  return visto;
exception
  -- Al capturar el error se deshace también el cambio de rol.
  when others then return sqlstate || ' ' || sqlerrm;
end;
$$;

-- Cada bloque parte sin sedes: así ninguna de otro criterio entra en el radio.

-- AC-1: ni el orden de alta ni el alfabético coinciden con el de distancia.
insert into public.branches (gym_id, name, location, is_public) values
  ('00000000-0000-4000-8000-00000000000a', 'Media', 'POINT(-77.92 21.58)', true),
  ('00000000-0000-4000-8000-00000000000b', 'Fuera', 'POINT(-77.92 21.98)', true),
  ('00000000-0000-4000-8000-00000000000a', 'Lejana', 'POINT(-77.92 21.78)', true),
  ('00000000-0000-4000-8000-00000000000b', 'Primera', 'POINT(-77.92 21.43)', true);
select is(
  pg_temp.buscar('sin gimnasio', 21.38, -77.92, 50),
  'Primera · Media · Lejana',
  'solo salen las sedes dentro del radio, de la más cercana a la más lejana'
);
select is(
  pg_temp.buscar('sin gimnasio', 21.38, -77.92, 1),
  'cero filas',
  'si no hay ninguna cerca, cero filas y sin error'
);
delete from public.branches;

-- AC-2: distancias calculadas a mano sobre el elipsoide WGS84. Con los ejes cambiados no saldrían.
insert into public.branches (gym_id, name, location, is_public) values
  ('00000000-0000-4000-8000-00000000000a', 'Norte', 'POINT(-82.38 23.23)', true),
  ('00000000-0000-4000-8000-00000000000a', 'Oeste', 'POINT(-82.48 23.13)', true);
select is(
  pg_temp.buscar('sin gimnasio', 23.13, -82.38, radio, $$ r.branch_name || ' ' || r.distance_km $$),
  esperado,
  format('desde La Habana, con radio %s', radio)
)
from (values
  (12, 'Oeste 10.24 · Norte 11.07'),
  (11, 'Oeste 10.24')
) as casos (radio, esperado);
delete from public.branches;

-- AC-3
insert into public.branches (gym_id, name, location, is_public) values
  ('00000000-0000-4000-8000-00000000000a', 'Habana', 'POINT(-82.38 23.13)', true),
  ('00000000-0000-4000-8000-00000000000a', 'Invertida', 'POINT(23.13 -82.38)', true);
select is(
  pg_temp.buscar('sin gimnasio', lat, lng, 1,
    $$ format('%s lat %s lng %s a %s', r.branch_name, r.latitude, r.longitude, r.distance_km) $$),
  esperado,
  format('desde lat %s, lng %s solo sale la sede de ese punto', lat, lng)
)
from (values
  (23.13, -82.38, 'Habana lat 23.13 lng -82.38 a 0.00'),
  (-82.38, 23.13, 'Invertida lat -82.38 lng 23.13 a 0.00')
) as casos (lat, lng, esperado);
delete from public.branches;

-- AC-4
insert into public.branches (gym_id, name, location, is_public) values
  ('00000000-0000-4000-8000-00000000000a', 'Borde', 'POINT(-82.45 23.05)', true);
select is(
  pg_temp.buscar('sin gimnasio', 23.13, -82.38, (
    select extensions.st_distance(location, 'POINT(-82.38 23.13)'::extensions.geography) + metros
    from public.branches
  ) / 1000),
  esperado,
  format('con el radio a %s m de la distancia real', metros)
)
from (values (1, 'Borde'), (-1, 'cero filas')) as casos (metros, esperado);
delete from public.branches;

-- AC-5: en cada pareja, la que debe salir después se da de alta antes; en la segunda, además, tiene el id menor.
insert into public.branches (id, gym_id, name, location, is_public)
select id::uuid, '00000000-0000-4000-8000-00000000000a', nombre,
  extensions.st_project('POINT(-82.38 23.13)'::extensions.geography, metros, pi() / 2), true
from (values
  ('00000000-0000-4000-8000-0000000000d2', 'Igual 2', 1000),
  ('00000000-0000-4000-8000-0000000000d1', 'Igual 1', 1000),
  ('00000000-0000-4000-8000-0000000000d3', 'A 5002 m', 5002),
  ('00000000-0000-4000-8000-0000000000d4', 'A 5001 m', 5001)
) as sedes (id, nombre, metros);
select is(
  pg_temp.buscar('sin gimnasio', 23.13, -82.38, 10, $$ r.branch_name || ' ' || r.distance_km $$),
  'Igual 1 1.00 · Igual 2 1.00 · A 5001 m 5.00 · A 5002 m 5.00',
  'ordena por la distancia sin redondear y desempata por id'
);
delete from public.branches;

-- AC-6
select is(
  pg_get_function_result(to_regprocedure('public.nearby_branches(double precision, double precision, double precision)')),
  'TABLE(branch_id uuid, gym_id uuid, gym_name text, branch_name text, address text, municipality text, '
    || 'province text, opening_hours text, latitude double precision, longitude double precision, distance_km numeric)',
  'el resultado tiene exactamente las columnas previstas'
);
insert into public.branches
  (id, gym_id, name, address, municipality, province, location, opening_hours, is_public) values
  ('00000000-0000-4000-8000-0000000000a1', '00000000-0000-4000-8000-00000000000a', 'Sede A1',
   'Calle 23 No. 100', 'Plaza', 'La Habana', 'POINT(-82.38 23.13)', 'Mo-Fr 06:00-22:00', true),
  ('00000000-0000-4000-8000-0000000000b1', '00000000-0000-4000-8000-00000000000b', 'Sede B1',
   null, null, null, 'POINT(-82.48 23.13)', null, true);
select is(
  pg_temp.buscar(quien, 23.13, -82.38, 12, $$ concat_ws('|', r.branch_id, r.gym_id, r.gym_name, r.branch_name,
    coalesce(r.address, 'nulo'), coalesce(r.municipality, 'nulo'), coalesce(r.province, 'nulo'),
    coalesce(r.opening_hours, 'nulo'), r.latitude, r.longitude, r.distance_km) $$),
  '00000000-0000-4000-8000-0000000000a1|00000000-0000-4000-8000-00000000000a|Gimnasio A|Sede A1|'
    || 'Calle 23 No. 100|Plaza|La Habana|Mo-Fr 06:00-22:00|23.13|-82.38|0.00 · '
    || '00000000-0000-4000-8000-0000000000b1|00000000-0000-4000-8000-00000000000b|Gimnasio B|Sede B1|'
    || 'nulo|nulo|nulo|nulo|23.13|-82.48|10.24',
  quien || ' recibe los datos de cada sede y el nombre de su gimnasio'
)
from unnest(array['sin gimnasio', 'dueño A']) as quien;

-- AC-7: además de las dos publicadas y activas. Una sede sin ubicación no puede estar publicada.
insert into public.branches (gym_id, name, location, is_public, is_active) values
  ('00000000-0000-4000-8000-00000000000a', 'Sin publicar', 'POINT(-82.39 23.13)', false, true),
  ('00000000-0000-4000-8000-00000000000a', 'Desactivada', 'POINT(-82.40 23.13)', true, false),
  ('00000000-0000-4000-8000-00000000000a', 'Sin ubicación', null, false, true);
select is(
  pg_temp.buscar(nombre, 23.13, -82.38, 12),
  'Sede A1 · Sede B1',
  nombre || ' solo recibe las sedes publicadas y activas'
)
from personas where rol = 'authenticated';
select is(
  (select format('%s con sedes, %s resultado distinto', count(*) filter (where visto like '(%'), count(distinct visto))
   from personas, pg_temp.buscar(nombre, 23.13, -82.38, 12, 'r::text') as visto
   where rol = 'authenticated'),
  '6 con sedes, 1 resultado distinto',
  'todas las personas reciben el mismo resultado, columna por columna'
);

-- AC-8
select is(
  pg_temp.buscar('anónimo', 23.13, -82.38, 12),
  '42501 permission denied for function nearby_branches',
  'anon no puede ejecutar nearby_branches'
);
select is(
  has_function_privilege('authenticated',
    to_regprocedure('public.nearby_branches(double precision, double precision, double precision)'), 'execute'),
  true,
  'authenticated puede ejecutar nearby_branches'
);
-- En una ACL, grantee 0 es PUBLIC; una ACL nula equivale a los permisos por defecto.
select is(
  (select bool_or(permiso.grantee = 0)
   from pg_proc as p, aclexplode(coalesce(p.proacl, acldefault('f', p.proowner))) as permiso
   where p.oid = to_regprocedure('public.nearby_branches(double precision, double precision, double precision)')),
  false,
  'PUBLIC no tiene permiso propio sobre nearby_branches'
);

-- AC-9
select is(
  (select prosecdef from pg_proc
   where oid = to_regprocedure('public.nearby_branches(double precision, double precision, double precision)')),
  true,
  'nearby_branches es security definer'
);
select is(
  (select provolatile::text from pg_proc
   where oid = to_regprocedure('public.nearby_branches(double precision, double precision, double precision)')),
  's',
  'nearby_branches es stable'
);
select is(
  (select proconfig from pg_proc
   where oid = to_regprocedure('public.nearby_branches(double precision, double precision, double precision)')),
  array['search_path=""'],
  'nearby_branches tiene el search_path vacío'
);
delete from public.branches;

-- AC-10
select is(
  pg_temp.buscar('sin gimnasio', lat, lng, radio),
  '22023 ' || mensaje,
  format('no se acepta lat %s, lng %s, radio %s',
    coalesce(lat::text, 'nula'), coalesce(lng::text, 'nula'), coalesce(radio::text, 'nulo'))
)
from (
  select valor, -82.38, 10, 'La latitud debe estar entre -90 y 90'
  from unnest('{NULL,NaN,Infinity,-Infinity,-90.1,90.1}'::double precision[]) as valor
  union all
  select 23.13, valor, 10, 'La longitud debe estar entre -180 y 180'
  from unnest('{NULL,NaN,Infinity,-Infinity,-180.1,180.1}'::double precision[]) as valor
  union all
  select 23.13, -82.38, valor, 'El radio debe ser mayor que 0 y de 100 km como máximo'
  from unnest('{NULL,NaN,Infinity,-Infinity,0,-1,100.1}'::double precision[]) as valor
) as casos (lat, lng, radio, mensaje);

-- AC-11: una sede en cada límite, para comprobar además que se busca en ese punto. 180 y -180 son el mismo.
insert into public.branches (gym_id, name, location, is_public) values
  ('00000000-0000-4000-8000-00000000000a', 'Polo norte', 'POINT(0 90)', true),
  ('00000000-0000-4000-8000-00000000000a', 'Polo sur', 'POINT(0 -90)', true),
  ('00000000-0000-4000-8000-00000000000a', 'Antimeridiano', 'POINT(180 0)', true);
select is(
  pg_temp.buscar('sin gimnasio', lat, lng, radio),
  esperado,
  format('se acepta el límite lat %s, lng %s, radio %s', lat, lng, radio)
)
from (values
  (90, 0, 1, 'Polo norte'),
  (-90, 0, 1, 'Polo sur'),
  (0, 180, 1, 'Antimeridiano'),
  (0, -180, 1, 'Antimeridiano'),
  (0, 180, 100, 'Antimeridiano')
) as casos (lat, lng, radio, esperado);

select * from finish();
rollback;
