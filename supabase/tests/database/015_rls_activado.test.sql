begin;
select plan(2);

-- AC-2
select is(
  (select relrowsecurity from pg_class where oid = to_regclass('public.' || tabla)),
  true,
  'RLS está activada en ' || tabla
)
from (values ('gyms')) as tablas (tabla);

-- AC-3: las filas son válidas, así que solo los permisos pueden rechazarlas
set local role anon;
select throws_ok(
  $$ insert into public.gyms (name, slug, accepted_currencies) values ('Demo', 'demo-anon', '{CUP}') $$,
  '42501',
  null,
  'anon no puede insertar en gyms'
);
reset role;

select * from finish();
rollback;
