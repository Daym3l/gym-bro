begin;
truncate auth.users, public.gyms cascade; -- Parte sin el seed; el rollback final lo restaura.
select plan(22);

-- 1 única dueña de A, y también entrenadora de A · 2 recepción de A · 3 y 4 dueños de B
insert into auth.users (id, email) values
  ('00000000-0000-4000-8000-000000000001', 'ana@example.com'),
  ('00000000-0000-4000-8000-000000000002', 'luis@example.com'),
  ('00000000-0000-4000-8000-000000000003', 'marta@example.com'),
  ('00000000-0000-4000-8000-000000000004', 'raul@example.com');
insert into public.gyms (id, name, slug, accepted_currencies) values
  ('00000000-0000-4000-8000-00000000000a', 'Gimnasio A', 'gimnasio-a', '{CUP}'),
  ('00000000-0000-4000-8000-00000000000b', 'Gimnasio B', 'gimnasio-b', '{CUP}');
insert into public.branches (id, gym_id, name) values
  ('00000000-0000-4000-8000-0000000000a1', '00000000-0000-4000-8000-00000000000a', 'Sede A1');
insert into public.gym_staff (gym_id, user_id, role) values
  ('00000000-0000-4000-8000-00000000000a', '00000000-0000-4000-8000-000000000001', 'owner'),
  ('00000000-0000-4000-8000-00000000000a', '00000000-0000-4000-8000-000000000001', 'trainer'),
  ('00000000-0000-4000-8000-00000000000a', '00000000-0000-4000-8000-000000000002', 'reception'),
  ('00000000-0000-4000-8000-00000000000b', '00000000-0000-4000-8000-000000000003', 'owner'),
  ('00000000-0000-4000-8000-00000000000b', '00000000-0000-4000-8000-000000000004', 'owner');

create function pg_temp.duenos(gimnasio uuid) returns bigint language sql as $$
  select count(*) from public.gym_staff where gym_id = gimnasio and role = 'owner';
$$;

-- AC-3: la función del trigger
select is(
  (select prosecdef from pg_proc where oid = to_regprocedure('public.enforce_last_owner()')),
  true,
  'enforce_last_owner es security definer'
);
select is(
  (select provolatile::text from pg_proc where oid = to_regprocedure('public.enforce_last_owner()')),
  'v',
  'enforce_last_owner es volatile'
);
select is(
  (select proconfig from pg_proc where oid = to_regprocedure('public.enforce_last_owner()')),
  array['search_path=""'],
  'enforce_last_owner tiene el search_path vacío'
);
select is(
  has_function_privilege(rol, to_regprocedure('public.enforce_last_owner()'), 'execute'),
  false,
  rol || ' no puede ejecutar enforce_last_owner'
)
from (values ('anon'), ('authenticated')) as roles (rol);
-- En una ACL, grantee 0 es PUBLIC; una ACL nula equivale a los permisos por defecto.
select is(
  (select bool_or(permiso.grantee = 0)
   from pg_proc as p, aclexplode(coalesce(p.proacl, acldefault('f', p.proowner))) as permiso
   where p.oid = to_regprocedure('public.enforce_last_owner()')),
  false,
  'PUBLIC no puede ejecutar enforce_last_owner'
);

-- AC-3: ni el rol de entrenadora de la misma persona ni los dueños de B cuentan
select throws_ok(
  format('%s where gym_id = %L and role = %L', sentencia, '00000000-0000-4000-8000-00000000000a', 'owner'),
  '23514',
  'El gimnasio debe conservar al menos un dueño',
  'la única dueña de A: ' || caso
)
from (values
  ('delete from public.gym_staff', 'no se puede borrar'),
  ($$ update public.gym_staff set role = 'reception' $$, 'no se le puede cambiar el rol'),
  ($$ update public.gym_staff set gym_id = '00000000-0000-4000-8000-00000000000b' $$,
   'no se puede mover a otro gimnasio')
) as casos (sentencia, caso);
select results_eq(
  $$ select user_id from public.gym_staff
     where gym_id = '00000000-0000-4000-8000-00000000000a' and role = 'owner' $$,
  $$ values ('00000000-0000-4000-8000-000000000001'::uuid) $$,
  'A conserva a su única dueña'
);

-- AC-3: lo que no quita al dueño se acepta
select lives_ok(
  $$ update public.gym_staff set branch_id = '00000000-0000-4000-8000-0000000000a1'
     where gym_id = '00000000-0000-4000-8000-00000000000a' and role = 'owner' $$,
  'a la única dueña se le puede asignar una sede'
);
select lives_ok(
  $$ update public.gym_staff set role = 'trainer'
     where gym_id = '00000000-0000-4000-8000-00000000000a' and role = 'reception' $$,
  'se puede cambiar el rol de la recepción'
);
select lives_ok(
  $$ delete from public.gym_staff
     where gym_id = '00000000-0000-4000-8000-00000000000a' and role = 'trainer' $$,
  'se puede quitar a los entrenadores'
);

-- AC-4: una sola sentencia que quita a los dos
select throws_ok(
  format('%s where gym_id = %L', sentencia, '00000000-0000-4000-8000-00000000000b'),
  '23514',
  'El gimnasio debe conservar al menos un dueño',
  'los dos dueños de B a la vez: ' || caso
)
from (values
  ('delete from public.gym_staff', 'no se pueden borrar'),
  ($$ update public.gym_staff set role = 'trainer' $$, 'no se les puede cambiar el rol')
) as casos (sentencia, caso);
select is(
  pg_temp.duenos('00000000-0000-4000-8000-00000000000b'),
  2::bigint,
  'B conserva a sus dos dueños'
);

-- AC-4: uno de los dos
select lives_ok(
  $$ update public.gym_staff set role = 'trainer'
     where gym_id = '00000000-0000-4000-8000-00000000000b'
       and user_id = '00000000-0000-4000-8000-000000000003' $$,
  'con dos dueños se puede cambiar el rol de uno'
);
select is(
  pg_temp.duenos('00000000-0000-4000-8000-00000000000b'),
  1::bigint,
  'tras el cambio B tiene un dueño'
);
select throws_ok(
  $$ delete from public.gym_staff
     where gym_id = '00000000-0000-4000-8000-00000000000b' and role = 'owner' $$,
  '23514',
  'El gimnasio debe conservar al menos un dueño',
  'el dueño que queda en B ya no se puede borrar'
);
select lives_ok(
  $$ update public.gym_staff set role = 'owner'
     where gym_id = '00000000-0000-4000-8000-00000000000b' and role = 'trainer' $$,
  'se puede volver a nombrar al segundo dueño'
);
select lives_ok(
  $$ delete from public.gym_staff
     where gym_id = '00000000-0000-4000-8000-00000000000b'
       and user_id = '00000000-0000-4000-8000-000000000004' $$,
  'con dos dueños se puede borrar uno'
);
select results_eq(
  $$ select user_id, role::text from public.gym_staff
     where gym_id = '00000000-0000-4000-8000-00000000000b' $$,
  $$ values ('00000000-0000-4000-8000-000000000003'::uuid, 'owner') $$,
  'en B queda la otra dueña'
);

select * from finish();
rollback;
