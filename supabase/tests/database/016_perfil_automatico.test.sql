begin;
select plan(14);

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
