begin;
truncate auth.users, public.gyms cascade; -- Parte sin el seed; el rollback final lo restaura.
select plan(157);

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
-- Se pide el id y no la estatura: una estatura nula se confundiría con «cero filas».
select is(
  pg_temp.ver(quien, format('select id::text from public.profiles where id = %L', p.id)),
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
  '42501 permission denied for table branches',
  'anon no ve ninguna sede'
);
select is(
  pg_temp.hacer('anónimo', $$ select id, gym_id, name, address, municipality, province, location, opening_hours
                              from public.branches $$),
  '42501 permission denied for table branches',
  'anon no puede leer las columnas que antes eran públicas'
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
  ('sin gimnasio', 'Sede B1'),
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
  ('sin gimnasio', 'Sede A1 · Sede B1'),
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

-- AC-16
select is(
  pg_temp.hacer(nombre, format(
    $$ insert into public.gym_staff (gym_id, user_id, role)
       values ('00000000-0000-4000-8000-00000000000a', %L, 'owner') $$, id
  )),
  '42501 new row violates row-level security policy for table "gym_staff"',
  nombre || ' no puede asignarse el rol de dueño'
)
from personas where nombre in ('sin gimnasio', 'socio A', 'recepción A', 'entrenador A');
select is(
  pg_temp.hacer(nombre, format($$ update public.gym_staff set role = 'owner' where user_id = %L $$, id)),
  '0',
  nombre || ' no puede cambiar el rol que tenga'
)
from personas where nombre in ('sin gimnasio', 'socio A', 'recepción A', 'entrenador A');

-- AC-3, como dueño
select is(
  pg_temp.hacer('dueño A', sentencia || $$ where user_id = '00000000-0000-4000-8000-000000000001' $$),
  '23514 El gimnasio debe conservar al menos un dueño',
  'el único dueño de A ' || caso
)
from (values
  ('delete from public.gym_staff', 'no puede quitarse a sí mismo'),
  ($$ update public.gym_staff set role = 'trainer' $$, 'no puede cambiarse el rol')
) as casos (sentencia, caso);
select is(
  pg_temp.ver('dueño A', $$ select user_id::text from public.gym_staff where role = 'owner' $$),
  '00000000-0000-4000-8000-000000000001',
  'el único dueño de A sigue siéndolo'
);

-- AC-17
select is(
  pg_temp.hacer('dueño A', format(
    $$ insert into public.gym_staff (gym_id, user_id, role)
       values (%L, '00000000-0000-4000-8000-000000000007', 'owner') $$, gimnasio
  )),
  esperado,
  'el dueño de A añade a otro dueño en ' || caso
)
from (values
  ('00000000-0000-4000-8000-00000000000a', '1', 'A: se acepta'),
  ('00000000-0000-4000-8000-00000000000b',
   '42501 new row violates row-level security policy for table "gym_staff"', 'B: se rechaza')
) as casos (gimnasio, esperado, caso);

-- AC-4, como dueño
select is(
  pg_temp.hacer('dueño A', sentencia || $$ where role = 'owner' $$),
  '23514 El gimnasio debe conservar al menos un dueño',
  'una sola sentencia no puede ' || caso
)
from (values
  ('delete from public.gym_staff', 'quitar a los dos dueños'),
  ($$ update public.gym_staff set role = 'trainer' $$, 'cambiar el rol de los dos dueños')
) as casos (sentencia, caso);
select is(
  pg_temp.ver('dueño A', $$ select user_id::text from public.gym_staff where role = 'owner' $$),
  '00000000-0000-4000-8000-000000000001 · 00000000-0000-4000-8000-000000000007',
  'los dos dueños de A se conservan'
);
select is(
  pg_temp.hacer('segundo dueño A', $$ update public.gym_staff set role = 'trainer'
                                      where user_id = '00000000-0000-4000-8000-000000000007' $$),
  '1',
  'con dos dueños, uno puede cambiarse el rol'
);
select is(
  pg_temp.hacer('dueño A', $$ update public.gym_staff set role = 'owner'
                              where user_id = '00000000-0000-4000-8000-000000000007' $$),
  '1',
  'el dueño de A vuelve a nombrarlo dueño'
);
select is(
  pg_temp.hacer('segundo dueño A', $$ delete from public.gym_staff
                                      where user_id = '00000000-0000-4000-8000-000000000007' $$),
  '1',
  'con dos dueños, uno puede quitarse a sí mismo'
);
select is(
  pg_temp.ver('dueño A', $$ select user_id::text from public.gym_staff where role = 'owner' $$),
  '00000000-0000-4000-8000-000000000001',
  'en A queda el otro dueño'
);

-- AC-18
select is(
  (select format('%s, %s, %s, %s', prosecdef, provolatile, proconfig, pg_get_function_result(oid))
   from pg_proc where oid = to_regprocedure('public.gym_staff_names(uuid)')),
  't, s, {"search_path=\"\""}, TABLE(staff_id uuid, user_id uuid, role gym_role, branch_id uuid, '
    || 'first_name text, last_name text)',
  'gym_staff_names es security definer, stable, con search_path vacío y sin la estatura'
);
-- En una ACL, grantee 0 es PUBLIC; una ACL nula equivale a los permisos por defecto.
select is(
  (select bool_or(permiso.grantee = 0)
   from pg_proc as p, aclexplode(coalesce(p.proacl, acldefault('f', p.proowner))) as permiso
   where p.oid = to_regprocedure('public.gym_staff_names(uuid)')),
  false,
  'PUBLIC no puede ejecutar gym_staff_names'
);
-- Ana tiene dos roles; Luis entró con código y aún no tiene nombre.
insert into public.gym_staff (gym_id, user_id, role) values
  ('00000000-0000-4000-8000-00000000000a', '00000000-0000-4000-8000-000000000001', 'trainer');
update public.profiles as p set first_name = n.first_name, last_name = n.last_name
from (values
  ('00000000-0000-4000-8000-000000000001'::uuid, 'Ana', 'Ruiz'),
  ('00000000-0000-4000-8000-000000000002', null, null),
  ('00000000-0000-4000-8000-000000000003', 'Eva', 'Paz')
) as n (id, first_name, last_name)
where p.id = n.id;
select is(
  pg_temp.ver('dueño A', $$ select format('%s: %s %s', role, coalesce(first_name, '-'), coalesce(last_name, '-'))
                            from public.gym_staff_names('00000000-0000-4000-8000-00000000000a') $$),
  'owner: Ana Ruiz · reception: - - · trainer: Ana Ruiz · trainer: Eva Paz',
  'el dueño de A ve una fila por rol, con el nombre de cada persona'
);
select is(
  pg_temp.hacer('dueño A', $$
    select 1 from public.gym_staff_names('00000000-0000-4000-8000-00000000000a') as n
    join public.gym_staff as s on s.id = n.staff_id and s.user_id = n.user_id and s.role = n.role
      and s.branch_id is not distinct from n.branch_id $$),
  '4',
  'staff_id, user_id, role y branch_id son los de cada fila de gym_staff'
);
select is(
  pg_temp.ver(quien, format('select first_name from public.gym_staff_names(%L)', gimnasio)),
  esperado,
  format('gym_staff_names: %s, %s', quien, caso)
)
from (values
  ('recepción A', '00000000-0000-4000-8000-00000000000a', 'cero filas', 'gimnasio A'),
  ('entrenador A', '00000000-0000-4000-8000-00000000000a', 'cero filas', 'gimnasio A'),
  ('socio A', '00000000-0000-4000-8000-00000000000a', 'cero filas', 'gimnasio A'),
  ('dueño B', '00000000-0000-4000-8000-00000000000a', 'cero filas', 'gimnasio A'),
  ('dueño A', '00000000-0000-4000-8000-00000000000b', 'cero filas', 'gimnasio B'),
  ('dueño A', '00000000-0000-4000-8000-0000000000ff', 'cero filas', 'gimnasio inexistente'),
  ('dueño A', null, 'cero filas', 'gimnasio nulo'),
  ('anónimo', '00000000-0000-4000-8000-00000000000a',
   '42501 permission denied for function gym_staff_names', 'gimnasio A')
) as casos (quien, gimnasio, esperado, caso);

-- AC-19
select is(
  pg_temp.ver('entrenador A', 'select first_name from public.members' || filtro),
  'cero filas',
  'el entrenador de A no lee members' || filtro
)
from unnest(array['', $$ where gym_id = '00000000-0000-4000-8000-00000000000a'$$]) as filtro;
select is(
  (select format('%s, %s, %s, %s', prosecdef, provolatile, proconfig, pg_get_function_result(oid))
   from pg_proc where oid = to_regprocedure('public.gym_member_names(uuid)')),
  't, s, {"search_path=\"\""}, TABLE(id uuid, first_name text, last_name text)',
  'gym_member_names es security definer, stable, con search_path vacío y solo devuelve id y nombre'
);
select is(
  (select bool_or(permiso.grantee = 0)
   from pg_proc as p, aclexplode(coalesce(p.proacl, acldefault('f', p.proowner))) as permiso
   where p.oid = to_regprocedure('public.gym_member_names(uuid)')),
  false,
  'PUBLIC no puede ejecutar gym_member_names'
);
select is(
  pg_temp.ver(quien, $$ select concat_ws(' ', right(id::text, 2), first_name, last_name)
                        from public.gym_member_names('00000000-0000-4000-8000-00000000000a') $$),
  'c1 Pablo Mora · c2 Nora Vega',
  quien || ' ve los nombres de los socios activos de A'
)
from unnest(array['entrenador A', 'recepción A', 'dueño A']) as quien;
select is(
  pg_temp.ver('entrenador A',
    $$ select first_name from public.gym_member_names('00000000-0000-4000-8000-00000000000b') $$),
  'cero filas',
  'el entrenador de A no ve los nombres de los socios de B'
);

-- AC-20
select is(
  pg_temp.ver(quien, format('select first_name from public.gym_member_names(%L)', gimnasio)),
  esperado,
  format('gym_member_names: %s, %s', quien, caso)
)
from (values
  ('socio A', '00000000-0000-4000-8000-00000000000a', 'cero filas', 'gimnasio A'),
  ('sin gimnasio', '00000000-0000-4000-8000-00000000000a', 'cero filas', 'gimnasio A'),
  ('dueño B', '00000000-0000-4000-8000-00000000000a', 'cero filas', 'gimnasio A'),
  ('entrenador A', '00000000-0000-4000-8000-0000000000ff', 'cero filas', 'gimnasio inexistente'),
  ('entrenador A', null, 'cero filas', 'gimnasio nulo'),
  ('anónimo', '00000000-0000-4000-8000-00000000000a',
   '42501 permission denied for function gym_member_names', 'gimnasio A')
) as casos (quien, gimnasio, esperado, caso);

-- AC-21
select is(
  pg_temp.ver('socio A', $$ select format('%s, activa %s', first_name, is_active) from public.members $$),
  'Pablo, activa t',
  'el socio de A ve solo su ficha'
);
select is(
  pg_temp.hacer('socio A', $$ update public.members set phone = '+53 5000 0009' $$),
  '0',
  'el socio de A no puede editar su ficha'
);
update public.members set is_active = false where id = '00000000-0000-4000-8000-0000000000c1';
select is(
  pg_temp.ver('socio A', $$ select format('%s, activa %s', first_name, is_active) from public.members $$),
  'Pablo, activa f',
  'el socio de A ve su ficha también desactivada'
);
select is(
  pg_temp.hacer('socio A', 'update public.members set is_active = true'),
  '0',
  'el socio de A no puede reactivar su ficha'
);
update public.members set is_active = true where id = '00000000-0000-4000-8000-0000000000c1';

-- AC-22
select is(
  pg_temp.hacer('recepción A', $$ insert into public.members (gym_id, first_name, last_name, phone, email)
    values ('00000000-0000-4000-8000-00000000000a', 'Rita', 'León', '+53 5000 0005', 'rita@example.com') $$),
  '1',
  'la recepción de A da de alta a una socia'
);
select is(
  pg_temp.hacer('recepción A', $$ update public.members
    set first_name = 'Rita María', last_name = 'León Gil', phone = '+53 5000 0006', email = 'rita.leon@example.com'
    where email = 'rita@example.com' $$),
  '1',
  'la recepción de A la edita'
);
select is(
  pg_temp.hacer('recepción A',
    $$ update public.members set is_active = false where email = 'rita.leon@example.com' $$),
  '1',
  'la recepción de A la desactiva'
);
select is(
  pg_temp.ver('recepción A', $$ select concat_ws(' ', first_name, last_name, phone, 'activa', is_active)
                                from public.members where email = 'rita.leon@example.com' $$),
  'Rita María León Gil +53 5000 0006 activa f',
  'los cambios de la recepción se guardan'
);
-- Caso de borde: lo correcto es reactivar la ficha, no crear otra
select is(
  pg_temp.hacer('recepción A', $$ insert into public.members (gym_id, first_name, last_name, email)
    values ('00000000-0000-4000-8000-00000000000a', 'Rita', 'León', 'rita.leon@example.com') $$),
  '23505 duplicate key value violates unique constraint "members_gym_id_email_key"',
  'el email de una socia desactivada no se puede repetir'
);
select is(
  pg_temp.hacer('recepción A',
    $$ update public.members set is_active = true where email = 'rita.leon@example.com' $$),
  '1',
  'la recepción de A la reactiva'
);

-- AC-23: en el alta, y después sobre una ficha sin vincular y sobre una vinculada
select is(
  pg_temp.hacer(p.nombre, format(sentencia, p.id)),
  '42501 permission denied for table members',
  format('%s no puede %s', p.nombre, caso)
)
from personas as p, (values
  ($$ insert into public.members (gym_id, user_id, first_name, last_name, phone)
      values ('00000000-0000-4000-8000-00000000000a', %L, 'Hugo', 'Paz', '+53 5000 0007') $$,
   'dar de alta una ficha vinculada a su cuenta'),
  ($$ update public.members set user_id = %L where id = '00000000-0000-4000-8000-0000000000c2' $$,
   'vincular una ficha a su cuenta'),
  ('update public.members set user_id = null where user_id is not null', 'desvincular una ficha')
) as casos (sentencia, caso)
where p.nombre in ('dueño A', 'recepción A');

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
from unnest(array['branches', 'gym_staff', 'members']) as tabla;

-- AC-25
select is(
  pg_temp.hacer('dueño A', format(sentencia, columna, valor)),
  '42501 permission denied for table ' || tabla,
  format('el dueño de A no puede %s %s en %s', caso, columna, tabla)
)
from (values
  ('branches', 'indicar', $$ insert into public.branches (gym_id, name, %I)
     values ('00000000-0000-4000-8000-00000000000a', 'Nueva', %L) $$),
  ('gym_staff', 'indicar', $$ insert into public.gym_staff (gym_id, user_id, role, %I)
     values ('00000000-0000-4000-8000-00000000000a', '00000000-0000-4000-8000-000000000005', 'trainer', %L) $$),
  ('gym_staff', 'cambiar', 'update public.gym_staff set %I = %L'),
  ('members', 'indicar', $$ insert into public.members (gym_id, first_name, last_name, phone, %I)
     values ('00000000-0000-4000-8000-00000000000a', 'Hugo', 'Paz', '+53 5000 0007', %L) $$),
  ('members', 'cambiar', 'update public.members set %I = %L'),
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
select is(
  pg_temp.hacer('dueño A',
    $$ update public.gym_staff set branch_id = '00000000-0000-4000-8000-0000000000a2' $$),
  '5',
  'sin filtro, el dueño de A cambia los cinco roles de A'
);
select results_eq(
  $$ select gym_id, count(*) from public.gym_staff
     where branch_id = '00000000-0000-4000-8000-0000000000a2' group by gym_id $$,
  $$ values ('00000000-0000-4000-8000-00000000000a'::uuid, 5::bigint) $$,
  'los roles que cambian son los de A'
);
select is(
  pg_temp.hacer('dueño A', $$ update public.members set last_name = 'Cambiado' $$),
  '4',
  'sin filtro, el dueño de A cambia cuatro fichas'
);
select results_eq(
  $$ select gym_id, count(*) from public.members where last_name = 'Cambiado' group by gym_id $$,
  $$ values ('00000000-0000-4000-8000-00000000000a'::uuid, 4::bigint) $$,
  'las fichas que cambian son las de A'
);

-- Caso de borde: sesión sin sub o cuenta borrada con la sesión aún válida
select is(
  pg_temp.ver(quien, format('select id::text from public.%I', tabla)),
  'cero filas',
  format('%s no ve nada en %s', quien, tabla)
)
from unnest(array['sesión sin sub', 'cuenta borrada']) as quien,
  unnest(array['profiles', 'gyms', 'gym_staff', 'members']) as tabla;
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
  ('gym_staff', $$ insert into public.gym_staff (gym_id, user_id, role)
     values ('00000000-0000-4000-8000-00000000000a', '00000000-0000-4000-8000-000000000005', 'trainer') $$),
  ('members', $$ insert into public.members (gym_id, first_name, last_name, phone)
     values ('00000000-0000-4000-8000-00000000000a', 'Hugo', 'Paz', '+53 5000 0007') $$),
  ('branches', $$ insert into public.branches (gym_id, name)
     values ('00000000-0000-4000-8000-00000000000a', 'Nueva') $$)
) as casos (tabla, sentencia);

select * from finish();
rollback;
