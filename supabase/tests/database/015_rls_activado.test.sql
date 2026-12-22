begin;
select plan(4);

-- Datos de apoyo para que las filas de AC-3 sean válidas
insert into auth.users (id, email) values
  ('00000000-0000-4000-8000-000000000001', 'ana@example.com');

-- AC-2
select is(
  (select relrowsecurity from pg_class where oid = to_regclass('public.' || tabla)),
  true,
  'RLS está activada en ' || tabla
)
from (values ('gyms'), ('profiles')) as tablas (tabla);

-- AC-3: las filas son válidas, así que solo los permisos pueden rechazarlas
set local role anon;
select throws_ok(
  $$ insert into public.gyms (name, slug, accepted_currencies) values ('Demo', 'demo-anon', '{CUP}') $$,
  '42501',
  null,
  'anon no puede insertar en gyms'
);
select throws_ok(
  $$ insert into public.profiles (id) values ('00000000-0000-4000-8000-000000000001') $$,
  '42501',
  null,
  'anon no puede insertar en profiles'
);
reset role;

select * from finish();
rollback;
