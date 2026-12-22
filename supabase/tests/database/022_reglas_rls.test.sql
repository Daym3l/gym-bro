begin;
select plan(73);

insert into auth.users (id, email) values
  ('00000000-0000-4000-8000-000000000001', 'ana@example.com'),
  ('00000000-0000-4000-8000-000000000002', 'luis@example.com'),
  ('00000000-0000-4000-8000-000000000003', 'eva@example.com'),
  ('00000000-0000-4000-8000-000000000004', 'pablo@example.com'),
  ('00000000-0000-4000-8000-000000000005', 'irene@example.com'),
  ('00000000-0000-4000-8000-000000000006', 'marta@example.com'),
  ('00000000-0000-4000-8000-000000000007', 'raul@example.com'),
  ('00000000-0000-4000-8000-000000000008', 'sofia@example.com'),
  ('00000000-0000-4000-8000-000000000009', 'omar@example.com');
insert into public.gyms (id, name, slug, accepted_currencies) values
  ('00000000-0000-4000-8000-00000000000a', 'Gimnasio A', 'gimnasio-a', '{CUP}'),
  ('00000000-0000-4000-8000-00000000000b', 'Gimnasio B', 'gimnasio-b', '{CUP}');
-- A: publicada, sin publicar y publicada pero desactivada · B: publicada y sin publicar
insert into public.branches (id, gym_id, name, location, is_public, is_active) values
  ('00000000-0000-4000-8000-0000000000a1', '00000000-0000-4000-8000-00000000000a', 'Sede A1',
   'POINT(-82.38 23.13)', true, true),
  ('00000000-0000-4000-8000-0000000000a2', '00000000-0000-4000-8000-00000000000a', 'Sede A2',
   null, false, true),
  ('00000000-0000-4000-8000-0000000000a3', '00000000-0000-4000-8000-00000000000a', 'Sede A3',
   'POINT(-82.39 23.13)', true, false),
  ('00000000-0000-4000-8000-0000000000b1', '00000000-0000-4000-8000-00000000000b', 'Sede B1',
   'POINT(-82.40 23.13)', true, true),
  ('00000000-0000-4000-8000-0000000000b2', '00000000-0000-4000-8000-00000000000b', 'Sede B2',
   null, false, true);
insert into public.gym_staff (gym_id, user_id, role, branch_id) values
  ('00000000-0000-4000-8000-00000000000a', '00000000-0000-4000-8000-000000000001', 'owner', null),
  ('00000000-0000-4000-8000-00000000000a', '00000000-0000-4000-8000-000000000002', 'reception',
   '00000000-0000-4000-8000-0000000000a1'),
  ('00000000-0000-4000-8000-00000000000a', '00000000-0000-4000-8000-000000000003', 'trainer', null),
  ('00000000-0000-4000-8000-00000000000b', '00000000-0000-4000-8000-000000000006', 'owner', null);
-- A: vinculado, sin vincular y desactivado · B: sin vincular
insert into public.members (id, gym_id, user_id, first_name, last_name, phone, email, is_active) values
  ('00000000-0000-4000-8000-0000000000c1', '00000000-0000-4000-8000-00000000000a',
   '00000000-0000-4000-8000-000000000004', 'Pablo', 'Mora', '+53 5000 0001', 'pablo@example.com', true),
  ('00000000-0000-4000-8000-0000000000c2', '00000000-0000-4000-8000-00000000000a',
   null, 'Nora', 'Vega', '+53 5000 0002', 'nora@example.com', true),
  ('00000000-0000-4000-8000-0000000000c3', '00000000-0000-4000-8000-00000000000a',
   null, 'Ciro', 'Sosa', '+53 5000 0003', 'ciro@example.com', false),
  ('00000000-0000-4000-8000-0000000000c4', '00000000-0000-4000-8000-00000000000b',
   null, 'Lola', 'Cruz', '+53 5000 0004', 'lola@example.com', true);

create temp table personas (nombre text primary key, rol text, id uuid);
insert into personas values
  ('anónimo', 'anon', null),
  ('dueño A', 'authenticated', '00000000-0000-4000-8000-000000000001'),
  ('recepción A', 'authenticated', '00000000-0000-4000-8000-000000000002'),
  ('entrenador A', 'authenticated', '00000000-0000-4000-8000-000000000003'),
  ('socio A', 'authenticated', '00000000-0000-4000-8000-000000000004'),
  ('sin gimnasio', 'authenticated', '00000000-0000-4000-8000-000000000005'),
  ('dueño B', 'authenticated', '00000000-0000-4000-8000-000000000006'),
  -- Empieza sin rol: se le nombra en AC-17.
  ('segundo dueño A', 'authenticated', '00000000-0000-4000-8000-000000000007'),
  -- Empieza sin rol: se le nombra en AC-24.
  ('dueña de A y B', 'authenticated', '00000000-0000-4000-8000-000000000008'),
  ('sesión sin sub', 'authenticated', null),
  ('cuenta borrada', 'authenticated', '00000000-0000-4000-8000-000000000009');
delete from auth.users where id = '00000000-0000-4000-8000-000000000009';

create function pg_temp.entrar(quien text) returns void language plpgsql as $$
declare
  p record;
begin
  select * into strict p from personas where nombre = quien;
  perform set_config('request.jwt.claims',
    case when p.id is null then '' else json_build_object('sub', p.id)::text end, true);
  perform set_config('role', p.rol, true);
end;
$$;

-- Ejecuta la sentencia como esa persona y conserva el cambio: filas afectadas, o el error.
create function pg_temp.hacer(quien text, sentencia text) returns text language plpgsql as $$
declare
  filas bigint;
begin
  perform pg_temp.entrar(quien);
  execute sentencia;
  get diagnostics filas = row_count;
  perform set_config('role', 'none', true);
  return filas::text;
exception
  -- Al capturar el error se deshace también el cambio de rol.
  when others then return sqlstate || ' ' || sqlerrm;
end;
$$;

-- Lo que ve esa persona con una consulta de una sola columna de texto, en orden, o el error.
create function pg_temp.ver(quien text, consulta text) returns text language plpgsql as $$
declare
  visto text;
begin
  perform pg_temp.entrar(quien);
  execute format(
    'select coalesce(string_agg(valor, '' · '' order by valor collate "C"), ''cero filas'') from (%s) as q (valor)',
    consulta
  ) into visto;
  perform set_config('role', 'none', true);
  return visto;
exception
  when others then return sqlstate || ' ' || sqlerrm;
end;
$$;

-- AC-10
select is(
  pg_temp.hacer(nombre, format(
    $$ update public.profiles set first_name = %L, last_name = 'Editado', height_m = 1.71 where id = %L $$,
    nombre, id
  )),
  '1',
  nombre || ' edita su perfil'
)
from personas where nombre in ('dueño A', 'recepción A', 'entrenador A', 'socio A', 'sin gimnasio', 'dueño B');
select is(
  pg_temp.ver(nombre, $$ select concat_ws(' ', first_name, last_name, height_m) from public.profiles $$),
  nombre || ' Editado 1.71',
  nombre || ' ve solo su perfil, con los cambios guardados'
)
from personas where nombre in ('dueño A', 'recepción A', 'entrenador A', 'socio A', 'sin gimnasio', 'dueño B');
select is(
  pg_temp.hacer(nombre, format('update public.profiles set %s where id = %L', cambio, id)),
  '42501 permission denied for table profiles',
  format('%s no puede cambiar su %s', nombre, split_part(cambio, ' ', 1))
)
from personas, unnest(array['id = gen_random_uuid()', 'created_at = now()']) as cambio
where nombre in ('dueño A', 'recepción A', 'entrenador A', 'socio A', 'sin gimnasio', 'dueño B');
select is(
  pg_temp.hacer(nombre, format($$ update public.profiles set first_name = 'Intruso' where id <> %L $$, id)),
  '0',
  nombre || ' no puede editar el perfil de otra persona'
)
from personas where nombre in ('dueño A', 'recepción A', 'entrenador A', 'socio A', 'sin gimnasio', 'dueño B');

-- AC-11
select is(
  pg_temp.ver(quien, format('select height_m::text from public.profiles where id = %L', p.id)),
  'cero filas',
  format('%s no ve el perfil de %s', quien, p.nombre)
)
from unnest(array['dueño A', 'recepción A']) as quien, personas as p
where p.nombre in ('socio A', 'entrenador A');

-- AC-12
select is(
  pg_temp.hacer('dueño A', $$ update public.gyms
    set name = 'Gimnasio Alfa', timezone = 'America/New_York', accepted_currencies = '{CUP,USD}'
    where id = '00000000-0000-4000-8000-00000000000a' $$),
  '1',
  'el dueño de A cambia nombre, zona horaria y monedas'
);
select is(
  pg_temp.ver('dueño A', $$ select concat_ws(' ', name, timezone, accepted_currencies) from public.gyms $$),
  'Gimnasio Alfa America/New_York {CUP,USD}',
  'los cambios del gimnasio se guardan'
);
select is(
  pg_temp.hacer('dueño A', format(
    $$ update public.gyms set %s where id = '00000000-0000-4000-8000-00000000000a' $$, cambio
  )),
  '42501 permission denied for table gyms',
  'el dueño de A no puede cambiar ' || split_part(cambio, ' ', 1)
)
from unnest(array[$$slug = 'otra-direccion'$$, 'id = gen_random_uuid()', 'created_at = now()']) as cambio;

-- AC-13
select is(
  pg_temp.ver('anónimo', 'select name from public.branches'),
  'Sede A1 · Sede B1',
  'anon ve exactamente las sedes publicadas y activas'
);
select is(
  pg_temp.hacer('anónimo', $$ select id, gym_id, name, address, municipality, province, location, opening_hours
                              from public.branches $$),
  '2',
  'anon puede leer todas las columnas públicas'
);
select is(
  pg_temp.hacer('anónimo', format('select %s from public.branches', columna)),
  '42501 permission denied for table branches',
  'anon no puede leer ' || columna
)
from unnest(array['is_active', 'created_at', 'is_public', '*']) as columna;

-- AC-14
select is(
  pg_temp.ver('socio A', 'select name from public.branches'),
  'Sede A1 · Sede A2 · Sede B1',
  'antes de desactivarla, el socio de A ve la sede A1'
);
select is(
  pg_temp.hacer('dueño A', $$ update public.branches set is_active = false
                              where id = '00000000-0000-4000-8000-0000000000a1' $$),
  '1',
  'el dueño de A desactiva la sede A1'
);
select is(
  pg_temp.ver(quien, 'select name from public.branches'),
  esperado,
  'con A1 desactivada: ' || quien
)
from (values
  ('anónimo', 'Sede B1'),
  ('socio A', 'Sede A2 · Sede B1'),
  ('dueño A', 'Sede A1 · Sede A2 · Sede A3 · Sede B1'),
  ('recepción A', 'Sede A1 · Sede A2 · Sede A3 · Sede B1'),
  ('entrenador A', 'Sede A1 · Sede A2 · Sede A3 · Sede B1')
) as casos (quien, esperado);
select is(
  pg_temp.ver('dueño A', $$ select format('pública %s, activa %s', is_public, is_active) from public.branches
                            where id = '00000000-0000-4000-8000-0000000000a1' $$),
  'pública t, activa f',
  'desactivar la sede no cambia is_public'
);
select is(
  pg_temp.hacer('dueño A', $$ update public.branches set is_active = true
                              where id = '00000000-0000-4000-8000-0000000000a1' $$),
  '1',
  'el dueño de A reactiva la sede A1'
);
select is(
  pg_temp.ver(quien, 'select name from public.branches'),
  esperado,
  'con A1 reactivada: ' || quien
)
from (values
  ('anónimo', 'Sede A1 · Sede B1'),
  ('socio A', 'Sede A1 · Sede A2 · Sede B1')
) as casos (quien, esperado);

-- AC-15: con la ficha activa ya se comprueba en AC-14
update public.members set is_active = false where id = '00000000-0000-4000-8000-0000000000c1';
select is(
  pg_temp.ver('socio A', 'select name from public.branches'),
  'Sede A1 · Sede B1',
  'con la ficha desactivada, el socio de A solo ve las publicadas y activas'
);
select is(
  pg_temp.ver('socio A', 'select name from public.gyms'),
  'cero filas',
  'con la ficha desactivada, el socio de A no ve su gimnasio'
);
update public.members set is_active = true where id = '00000000-0000-4000-8000-0000000000c1';

-- AC-24
insert into public.gym_staff (gym_id, user_id, role) values
  ('00000000-0000-4000-8000-00000000000a', '00000000-0000-4000-8000-000000000008', 'owner'),
  ('00000000-0000-4000-8000-00000000000b', '00000000-0000-4000-8000-000000000008', 'owner');
select is(
  pg_temp.hacer('dueña de A y B', format(
    $$ update public.%I set gym_id = '00000000-0000-4000-8000-00000000000b'
       where gym_id = '00000000-0000-4000-8000-00000000000a' $$, tabla
  )),
  '42501 permission denied for table ' || tabla,
  'la dueña de A y de B no puede mover filas de ' || tabla
)
from unnest(array['branches']) as tabla;

-- AC-25
select is(
  pg_temp.hacer('dueño A', format(sentencia, columna, valor)),
  '42501 permission denied for table ' || tabla,
  format('el dueño de A no puede %s %s en %s', caso, columna, tabla)
)
from (values
  ('branches', 'indicar', $$ insert into public.branches (gym_id, name, %I)
     values ('00000000-0000-4000-8000-00000000000a', 'Nueva', %L) $$),
  ('branches', 'cambiar', 'update public.branches set %I = %L')
) as casos (tabla, caso, sentencia), (values
  ('id', '00000000-0000-4000-8000-0000000000ee'),
  ('created_at', '2020-01-01')
) as columnas (columna, valor);

-- AC-26
select is(
  pg_temp.hacer('dueño A', $$ update public.branches set municipality = 'Playa' $$),
  '3',
  'sin filtro, el dueño de A cambia tres sedes'
);
select results_eq(
  $$ select name from public.branches where municipality = 'Playa' order by name $$,
  $$ values ('Sede A1'), ('Sede A2'), ('Sede A3') $$,
  'las sedes que cambian son las de A'
);

-- Caso de borde: sesión sin sub o cuenta borrada con la sesión aún válida
select is(
  pg_temp.ver(quien, format('select id::text from public.%I', tabla)),
  'cero filas',
  format('%s no ve nada en %s', quien, tabla)
)
from unnest(array['sesión sin sub', 'cuenta borrada']) as quien,
  unnest(array['profiles', 'gyms']) as tabla;
select is(
  pg_temp.ver(quien, 'select name from public.branches'),
  'Sede A1 · Sede B1',
  quien || ' ve las sedes publicadas y activas, como cualquiera'
)
from unnest(array['sesión sin sub', 'cuenta borrada']) as quien;
select is(
  pg_temp.hacer(quien, sentencia),
  format('42501 new row violates row-level security policy for table "%s"', tabla),
  format('%s no puede insertar en %s', quien, tabla)
)
from unnest(array['sesión sin sub', 'cuenta borrada']) as quien, (values
  ('branches', $$ insert into public.branches (gym_id, name)
     values ('00000000-0000-4000-8000-00000000000a', 'Nueva') $$)
) as casos (tabla, sentencia);

select * from finish();
rollback;
