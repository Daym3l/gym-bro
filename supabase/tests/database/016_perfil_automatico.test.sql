begin;
truncate auth.users, public.gyms cascade; -- Parte sin el seed; el rollback final lo restaura.
select plan(36);

insert into public.gyms (id, name, slug, accepted_currencies) values
  ('00000000-0000-4000-8000-00000000000a', 'Gimnasio A', 'gimnasio-a', '{CUP}'),
  ('00000000-0000-4000-8000-00000000000b', 'Gimnasio B', 'gimnasio-b', '{CUP}');

-- AC-1
insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-4000-8000-000000000001', 'ana@example.com', null),
  ('00000000-0000-4000-8000-000000000002', 'luis@example.com', '{}');
select results_eq(
  format(
    $$ select first_name, last_name, height_m from public.profiles where id = %L $$,
    id
  ),
  $$ values (null::text, null::text, null::numeric) $$,
  'una cuenta con metadatos ' || caso || ' tiene un solo perfil, sin datos'
)
from (values
  ('00000000-0000-4000-8000-000000000001', 'nulos'),
  ('00000000-0000-4000-8000-000000000002', 'vacíos')
) as casos (id, caso);

-- AC-7
insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-4000-8000-000000000003', 'eva@example.com',
   '{"id": "00000000-0000-4000-8000-0000000000ff", "height_m": 1.78, "role": "owner",
     "gym_id": "00000000-0000-4000-8000-00000000000a"}');
select results_eq(
  $$ select id, height_m from public.profiles
     where id in ('00000000-0000-4000-8000-000000000003', '00000000-0000-4000-8000-0000000000ff') $$,
  $$ values ('00000000-0000-4000-8000-000000000003'::uuid, null::numeric) $$,
  'el perfil conserva el id de la cuenta e ignora la estatura de los metadatos'
);
select is_empty(
  $$ select 1 from public.gym_staff
     where user_id = '00000000-0000-4000-8000-000000000003'
        or gym_id = '00000000-0000-4000-8000-00000000000a' $$,
  'los metadatos no dan un rol en el gimnasio'
);
select is_empty(
  $$ select 1 from public.members
     where user_id = '00000000-0000-4000-8000-000000000003'
        or gym_id = '00000000-0000-4000-8000-00000000000a' $$,
  'los metadatos no crean una ficha de socio'
);

-- AC-8
insert into public.members (id, gym_id, first_name, last_name, email) values
  ('00000000-0000-4000-8000-0000000000b1', '00000000-0000-4000-8000-00000000000b',
   'Raúl', 'Díaz', 'raul@example.com');
insert into auth.users (id, email) values
  ('00000000-0000-4000-8000-000000000004', 'raul@example.com');
select results_eq(
  $$ select user_id from public.members where id = '00000000-0000-4000-8000-0000000000b1' $$,
  $$ values (null::uuid) $$,
  'un socio con el mismo email no se vincula solo'
);

-- AC-9
insert into auth.users (id, email) values
  ('00000000-0000-4000-8000-000000000005', 'marta@example.com');
update public.profiles set first_name = 'Marta', last_name = 'Gil'
where id = '00000000-0000-4000-8000-000000000005';
update auth.users
set raw_user_meta_data = '{"given_name": "Otra", "family_name": "Persona", "full_name": "Otra Persona"}'
where id = '00000000-0000-4000-8000-000000000005';
select results_eq(
  $$ select first_name, last_name from public.profiles
     where id = '00000000-0000-4000-8000-000000000005' $$,
  $$ values ('Marta', 'Gil') $$,
  'cambiar los metadatos no cambia el perfil'
);

-- AC-11
select is(
  (select prosecdef from pg_proc where oid = to_regprocedure('public.handle_new_user()')),
  true,
  'handle_new_user es security definer'
);
select is(
  (select provolatile::text from pg_proc where oid = to_regprocedure('public.handle_new_user()')),
  'v',
  'handle_new_user es volatile'
);
select is(
  (select proconfig from pg_proc where oid = to_regprocedure('public.handle_new_user()')),
  array['search_path=""'],
  'handle_new_user tiene el search_path vacío'
);
select is(
  has_function_privilege(rol, to_regprocedure('public.handle_new_user()'), 'execute'),
  false,
  rol || ' no puede ejecutar handle_new_user'
)
from (values ('anon'), ('authenticated')) as roles (rol);

-- AC-2
insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-4000-8000-000000000011', 'sofia@example.com', '{"full_name": "Sofía Cruz"}'),
  ('00000000-0000-4000-8000-000000000012', 'pablo@example.com', '{"full_name": "Pablo Mora"}'),
  ('00000000-0000-4000-8000-000000000013', 'irene@example.com', '{"given_name": "Irene", "family_name": "Sosa"}');
select results_eq(
  $$ select id, first_name, last_name from public.profiles
     where id in ('00000000-0000-4000-8000-000000000011',
                  '00000000-0000-4000-8000-000000000012',
                  '00000000-0000-4000-8000-000000000013')
     order by id $$,
  $$ values
     ('00000000-0000-4000-8000-000000000011'::uuid, 'Sofía Cruz', null),
     ('00000000-0000-4000-8000-000000000012'::uuid, 'Pablo Mora', null),
     ('00000000-0000-4000-8000-000000000013'::uuid, 'Irene', 'Sosa') $$,
  'varias cuentas en una sentencia tienen cada una su perfil con su nombre'
);

-- AC-3, AC-4, AC-5, AC-6: una cuenta por caso
create temporary table casos_nombre (
  id uuid primary key default gen_random_uuid(),
  orden int generated always as identity,
  metadatos jsonb,
  nombre text,
  apellidos text,
  caso text not null
) on commit drop;
insert into casos_nombre (metadatos, nombre, apellidos, caso) values
  -- AC-3
  ('{"full_name": "Ana Pérez López"}', 'Ana Pérez López', null, 'AC-3: solo full_name'),
  ('{"name": "Ana Pérez López"}', 'Ana Pérez López', null, 'AC-3: solo name'),
  ('{"name": "anita", "full_name": "Ana Pérez López"}', 'Ana Pérez López', null, 'AC-3: full_name manda sobre name'),
  -- AC-4
  ('{"given_name": "Ana", "family_name": "Pérez López", "full_name": "Ana Pérez López"}',
   'Ana', 'Pérez López', 'AC-4: given_name y family_name'),
  ('{"given_name": "Ana", "full_name": "Ana Pérez López"}', 'Ana', null, 'AC-4: given_name sin family_name'),
  -- AC-5
  ('{"full_name": "", "name": "Ana"}', 'Ana', null, 'AC-5: full_name vacío'),
  ('{"full_name": " \t\n ", "name": "Ana"}', 'Ana', null, 'AC-5: full_name de solo espacios'),
  ('{"full_name": 123, "name": "Ana"}', 'Ana', null, 'AC-5: full_name numérico'),
  ('{"full_name": {"a": "b"}, "name": "Ana"}', 'Ana', null, 'AC-5: full_name objeto'),
  ('{"full_name": ["Eva"], "name": "Ana"}', 'Ana', null, 'AC-5: full_name lista'),
  ('{"full_name": null, "name": "Ana"}', 'Ana', null, 'AC-5: full_name nulo'),
  ('{"given_name": " ", "family_name": "Pérez", "full_name": "Ana Pérez"}',
   'Ana Pérez', null, 'AC-5: given_name inválido con family_name'),
  ('{"given_name": "Ana", "family_name": 7}', 'Ana', null, 'AC-5: family_name inválido'),
  ('{"given_name": 1, "family_name": [], "full_name": {}, "name": ""}', null, null, 'AC-5: ninguna clave válida'),
  ('[]', null, null, 'AC-5: metadatos que son una lista'),
  ('["full_name"]', null, null, 'AC-5: metadatos que son una lista con el nombre de una clave'),
  ('"texto"', null, null, 'AC-5: metadatos que son un texto'),
  -- AC-6
  ('{"full_name": "  Ana \t Pérez\r\n\nLópez \n"}', 'Ana Pérez López', null, 'AC-6: espacios sobrantes'),
  (jsonb_build_object('full_name', repeat('a', 10000)), repeat('a', 100), null, 'AC-6: 10 000 caracteres'),
  (jsonb_build_object('full_name', repeat('a', 99) || ' ' || repeat('b', 50)), repeat('a', 99), null,
   'AC-6: el recorte no deja un espacio final');
select lives_ok(
  $$ insert into auth.users (id, email, raw_user_meta_data)
     select id, 'caso' || orden || '@example.com', metadatos from casos_nombre $$,
  'AC-5: ningún nombre ni metadato inválido impide crear la cuenta'
);
select results_eq(
  format('select first_name, last_name from public.profiles where id = %L', id),
  format('values (%L::text, %L::text)', nombre, apellidos),
  caso
)
from casos_nombre
order by orden;

-- AC-10: al final, porque la constraint impide crear más perfiles
alter table public.profiles add constraint profiles_prueba_bloqueo check (false) not valid;
select throws_ok(
  $$ insert into auth.users (id, email) values
     ('00000000-0000-4000-8000-000000000006', 'sin-perfil@example.com') $$,
  '23514',
  'new row for relation "profiles" violates check constraint "profiles_prueba_bloqueo"',
  'si no se puede crear el perfil, la cuenta falla con el error original'
);
select is_empty(
  $$ select 1 from auth.users where id = '00000000-0000-4000-8000-000000000006' $$,
  'no queda una cuenta sin perfil'
);

select * from finish();
rollback;
