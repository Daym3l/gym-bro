begin;
truncate auth.users, public.gyms cascade; -- Parte sin el seed; el rollback final lo restaura.
select plan(21);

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
-- A: publicada, sin publicar y publicada pero desactivada · B: publicada y sin publicar
insert into public.branches (gym_id, name, location, is_public, is_active) values
  ('00000000-0000-4000-8000-00000000000a', 'Sede A1', 'POINT(-82.38 23.13)', true, true),
  ('00000000-0000-4000-8000-00000000000a', 'Sede A2', null, false, true),
  ('00000000-0000-4000-8000-00000000000a', 'Sede A3', 'POINT(-82.39 23.13)', true, false),
  ('00000000-0000-4000-8000-00000000000b', 'Sede B1', 'POINT(-82.40 23.13)', true, true),
  ('00000000-0000-4000-8000-00000000000b', 'Sede B2', null, false, true);
insert into public.gym_staff (gym_id, user_id, role) values
  ('00000000-0000-4000-8000-00000000000a', '00000000-0000-4000-8000-000000000001', 'owner'),
  ('00000000-0000-4000-8000-00000000000a', '00000000-0000-4000-8000-000000000002', 'reception'),
  ('00000000-0000-4000-8000-00000000000a', '00000000-0000-4000-8000-000000000003', 'trainer'),
  ('00000000-0000-4000-8000-00000000000b', '00000000-0000-4000-8000-000000000006', 'owner');
insert into public.members (gym_id, user_id, first_name, last_name, email) values
  ('00000000-0000-4000-8000-00000000000a', '00000000-0000-4000-8000-000000000004',
   'Pablo', 'Mora', 'pablo@example.com');

-- Lo que ve esa persona en branches, en orden, o el error. Sin persona, es anon.
create function pg_temp.ver(persona uuid, columna text) returns text language plpgsql as $$
declare
  visto text;
begin
  perform set_config('request.jwt.claims',
    case when persona is null then '' else json_build_object('sub', persona)::text end, true);
  perform set_config('role', case when persona is null then 'anon' else 'authenticated' end, true);
  execute format(
    'select coalesce(string_agg(q::text, '' · '' order by q::text collate "C"), ''cero filas'')
     from (select %s from public.branches) as q',
    columna
  ) into visto;
  perform set_config('role', 'none', true);
  return visto;
exception
  -- Al capturar el error se deshace también el cambio de rol.
  when others then return sqlstate || ' ' || sqlerrm;
end;
$$;

-- AC-15
select is(
  pg_temp.ver(null, columna),
  '42501 permission denied for table branches',
  'anon no puede leer ' || columna
)
from unnest(array[
  'id', 'gym_id', 'name', 'address', 'municipality', 'province', 'location', 'opening_hours',
  'is_public', 'is_active', 'created_at', '*'
]) as columna;
select is_empty(
  $$ select permiso
     from unnest(array['SELECT', 'INSERT', 'UPDATE', 'DELETE', 'TRUNCATE', 'REFERENCES', 'TRIGGER', 'MAINTAIN'])
       as permiso
     where has_table_privilege('anon', 'public.branches', permiso) $$,
  'anon no tiene ningún permiso sobre la tabla branches'
);
select is_empty(
  $$ select permiso
     from unnest(array['SELECT', 'INSERT', 'UPDATE', 'REFERENCES']) as permiso
     where has_any_column_privilege('anon', 'public.branches', permiso) $$,
  'anon no tiene ningún permiso sobre las columnas de branches'
);

-- AC-16
select policy_roles_are(
  'public', 'branches', 'branches_select_public', array['authenticated'],
  'la política de sedes publicadas se aplica solo a authenticated'
);
select is(
  pg_temp.ver(persona, 'name'),
  esperado,
  quien || ' ve las mismas sedes que antes'
)
from (values
  ('sin gimnasio', '00000000-0000-4000-8000-000000000005'::uuid, '("Sede A1") · ("Sede B1")'),
  ('socio A', '00000000-0000-4000-8000-000000000004', '("Sede A1") · ("Sede A2") · ("Sede B1")'),
  ('entrenador A', '00000000-0000-4000-8000-000000000003',
   '("Sede A1") · ("Sede A2") · ("Sede A3") · ("Sede B1")'),
  ('recepción A', '00000000-0000-4000-8000-000000000002',
   '("Sede A1") · ("Sede A2") · ("Sede A3") · ("Sede B1")'),
  ('dueño A', '00000000-0000-4000-8000-000000000001',
   '("Sede A1") · ("Sede A2") · ("Sede A3") · ("Sede B1")'),
  ('dueño B', '00000000-0000-4000-8000-000000000006', '("Sede A1") · ("Sede B1") · ("Sede B2")')
) as casos (quien, persona, esperado);

select * from finish();
rollback;
