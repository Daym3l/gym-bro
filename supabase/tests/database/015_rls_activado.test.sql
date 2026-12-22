begin;
truncate auth.users, public.gyms cascade; -- Parte sin el seed; el rollback final lo restaura.
select plan(10);

-- Datos de apoyo para que las filas de AC-3 sean válidas
insert into auth.users (id, email) values
  ('00000000-0000-4000-8000-000000000001', 'ana@example.com'),
  ('00000000-0000-4000-8000-000000000002', 'luis@example.com');
insert into public.profiles (id) values
  ('00000000-0000-4000-8000-000000000001')
on conflict (id) do nothing;
insert into public.gyms (id, name, slug, accepted_currencies) values
  ('00000000-0000-4000-8000-00000000000a', 'Gimnasio A', 'gimnasio-a', '{CUP}');

-- AC-2
select is(
  (select relrowsecurity from pg_class where oid = to_regclass('public.' || tabla)),
  true,
  'RLS está activada en ' || tabla
)
from (values ('gyms'), ('profiles'), ('branches'), ('gym_staff'), ('members')) as tablas (tabla);

-- AC-3: las filas son válidas, así que solo los permisos pueden rechazarlas
set local role anon;
select throws_ok(
  $$ insert into public.gyms (name, slug, accepted_currencies) values ('Demo', 'demo-anon', '{CUP}') $$,
  '42501',
  null,
  'anon no puede insertar en gyms'
);
select throws_ok(
  $$ insert into public.profiles (id) values ('00000000-0000-4000-8000-000000000002') $$,
  '42501',
  null,
  'anon no puede insertar en profiles'
);
select throws_ok(
  $$ insert into public.branches (gym_id, name) values ('00000000-0000-4000-8000-00000000000a', 'Sede') $$,
  '42501',
  null,
  'anon no puede insertar en branches'
);
select throws_ok(
  $$ insert into public.gym_staff (gym_id, user_id, role)
     values ('00000000-0000-4000-8000-00000000000a', '00000000-0000-4000-8000-000000000001', 'owner') $$,
  '42501',
  null,
  'anon no puede insertar en gym_staff'
);
select throws_ok(
  $$ insert into public.members (gym_id, first_name, last_name, phone)
     values ('00000000-0000-4000-8000-00000000000a', 'Eva', 'Ruiz', '+53 5000 0001') $$,
  '42501',
  null,
  'anon no puede insertar en members'
);
reset role;

select * from finish();
rollback;
