begin;
truncate auth.users, public.gyms cascade; -- Parte sin el seed; el rollback final lo restaura.
select plan(57);

-- Gimnasios A y B · sede a1 (de A)
-- 1 dueño de A · 2 recepción de A · 3 entrenador de A · 4 dueño y entrenador de A, y además socio
-- 5 dueño de B · 6 socio de A · 7 sin gimnasio · 8 recepción de A, solo en la sede a1
-- 9 cuenta con el email de una ficha de A sin vincular · 10 socia de A que borra su cuenta
insert into auth.users (id, email) values
  ('00000000-0000-4000-8000-000000000001', 'ana@example.com'),
  ('00000000-0000-4000-8000-000000000002', 'luis@example.com'),
  ('00000000-0000-4000-8000-000000000003', 'eva@example.com'),
  ('00000000-0000-4000-8000-000000000004', 'raul@example.com'),
  ('00000000-0000-4000-8000-000000000005', 'marta@example.com'),
  ('00000000-0000-4000-8000-000000000006', 'pablo@example.com'),
  ('00000000-0000-4000-8000-000000000007', 'irene@example.com'),
  ('00000000-0000-4000-8000-000000000008', 'sofia@example.com'),
  ('00000000-0000-4000-8000-000000000009', 'omar@example.com'),
  ('00000000-0000-4000-8000-000000000010', 'lola@example.com');
insert into public.gyms (id, name, slug, accepted_currencies) values
  ('00000000-0000-4000-8000-00000000000a', 'Gimnasio A', 'gimnasio-a', '{CUP}'),
  ('00000000-0000-4000-8000-00000000000b', 'Gimnasio B', 'gimnasio-b', '{CUP}');
insert into public.branches (id, gym_id, name) values
  ('00000000-0000-4000-8000-0000000000a1', '00000000-0000-4000-8000-00000000000a', 'Sede A1');
insert into public.gym_staff (gym_id, user_id, role, branch_id) values
  ('00000000-0000-4000-8000-00000000000a', '00000000-0000-4000-8000-000000000001', 'owner', null),
  ('00000000-0000-4000-8000-00000000000a', '00000000-0000-4000-8000-000000000002', 'reception', null),
  ('00000000-0000-4000-8000-00000000000a', '00000000-0000-4000-8000-000000000003', 'trainer', null),
  ('00000000-0000-4000-8000-00000000000a', '00000000-0000-4000-8000-000000000004', 'owner', null),
  ('00000000-0000-4000-8000-00000000000a', '00000000-0000-4000-8000-000000000004', 'trainer', null),
  ('00000000-0000-4000-8000-00000000000b', '00000000-0000-4000-8000-000000000005', 'owner', null),
  ('00000000-0000-4000-8000-00000000000a', '00000000-0000-4000-8000-000000000008', 'reception',
   '00000000-0000-4000-8000-0000000000a1');
insert into public.members (gym_id, user_id, first_name, last_name, email) values
  ('00000000-0000-4000-8000-00000000000a', '00000000-0000-4000-8000-000000000006',
   'Pablo', 'Mora', 'pablo@example.com'),
  ('00000000-0000-4000-8000-00000000000a', null, 'Nora', 'Vega', 'nora@example.com'),
  ('00000000-0000-4000-8000-00000000000a', '00000000-0000-4000-8000-000000000004',
   'Raúl', 'Díaz', 'raul@example.com'),
  ('00000000-0000-4000-8000-00000000000a', null, 'Omar', 'Gil', 'omar@example.com'),
  ('00000000-0000-4000-8000-00000000000a', '00000000-0000-4000-8000-000000000010',
   'Lola', 'Cruz', 'lola@example.com'),
  ('00000000-0000-4000-8000-00000000000b', null, 'Ciro', 'Sosa', 'ciro@example.com');

-- Cambia la persona de la sesión.
create function pg_temp.entrar(persona uuid) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', persona)::text, true);
$$;

-- AC-15: is_gym_staff
select is(
  (select prosecdef from pg_proc where oid = to_regprocedure('public.is_gym_staff(uuid, public.gym_role[])')),
  true,
  'is_gym_staff es security definer'
);
select is(
  (select provolatile::text from pg_proc
   where oid = to_regprocedure('public.is_gym_staff(uuid, public.gym_role[])')),
  's',
  'is_gym_staff es stable'
);
select is(
  (select proconfig from pg_proc where oid = to_regprocedure('public.is_gym_staff(uuid, public.gym_role[])')),
  array['search_path=""'],
  'is_gym_staff tiene el search_path vacío'
);
select is(
  has_function_privilege(rol, to_regprocedure('public.is_gym_staff(uuid, public.gym_role[])'), 'execute'),
  true,
  rol || ' puede ejecutar is_gym_staff'
)
from (values ('anon'), ('authenticated'), ('service_role')) as roles (rol);
-- En una ACL, grantee 0 es PUBLIC; una ACL nula equivale a los permisos por defecto.
select is(
  (select bool_or(permiso.grantee = 0)
   from pg_proc as p, aclexplode(coalesce(p.proacl, acldefault('f', p.proowner))) as permiso
   where p.oid = to_regprocedure('public.is_gym_staff(uuid, public.gym_role[])')),
  false,
  'PUBLIC no tiene permiso propio sobre is_gym_staff'
);

-- AC-15: is_gym_member
select is(
  (select prosecdef from pg_proc where oid = to_regprocedure('public.is_gym_member(uuid)')),
  true,
  'is_gym_member es security definer'
);
select is(
  (select provolatile::text from pg_proc where oid = to_regprocedure('public.is_gym_member(uuid)')),
  's',
  'is_gym_member es stable'
);
select is(
  (select proconfig from pg_proc where oid = to_regprocedure('public.is_gym_member(uuid)')),
  array['search_path=""'],
  'is_gym_member tiene el search_path vacío'
);
select is(
  has_function_privilege(rol, to_regprocedure('public.is_gym_member(uuid)'), 'execute'),
  true,
  rol || ' puede ejecutar is_gym_member'
)
from (values ('anon'), ('authenticated'), ('service_role')) as roles (rol);
select is(
  (select bool_or(permiso.grantee = 0)
   from pg_proc as p, aclexplode(coalesce(p.proacl, acldefault('f', p.proowner))) as permiso
   where p.oid = to_regprocedure('public.is_gym_member(uuid)')),
  false,
  'PUBLIC no tiene permiso propio sobre is_gym_member'
);

set local role authenticated;

-- AC-1
select pg_temp.entrar('00000000-0000-4000-8000-000000000001');
select is(
  public.is_gym_staff('00000000-0000-4000-8000-00000000000a', array[rol]::public.gym_role[]),
  rol = 'owner',
  'dueño de A: pregunta por ' || rol
)
from (values ('owner'), ('reception'), ('trainer')) as casos (rol);
select pg_temp.entrar('00000000-0000-4000-8000-000000000002');
select is(
  public.is_gym_staff('00000000-0000-4000-8000-00000000000a', array[rol]::public.gym_role[]),
  rol = 'reception',
  'recepción de A: pregunta por ' || rol
)
from (values ('owner'), ('reception'), ('trainer')) as casos (rol);
select pg_temp.entrar('00000000-0000-4000-8000-000000000003');
select is(
  public.is_gym_staff('00000000-0000-4000-8000-00000000000a', array[rol]::public.gym_role[]),
  rol = 'trainer',
  'entrenador de A: pregunta por ' || rol
)
from (values ('owner'), ('reception'), ('trainer')) as casos (rol);

-- AC-2
select pg_temp.entrar('00000000-0000-4000-8000-000000000004');
select is(
  public.is_gym_staff('00000000-0000-4000-8000-00000000000a', roles::public.gym_role[]),
  esperado,
  'dueño y entrenador de A: pregunta por ' || roles
)
from (values
  ('{owner}', true),
  ('{trainer}', true),
  ('{reception,trainer}', true),
  ('{reception}', false)
) as casos (roles, esperado);

-- AC-3
select pg_temp.entrar('00000000-0000-4000-8000-000000000005');
select is(
  public.is_gym_staff('00000000-0000-4000-8000-00000000000a', '{owner,reception,trainer}'),
  false,
  'el dueño de B no es staff de A'
);
select is(
  public.is_gym_staff('00000000-0000-4000-8000-00000000000b', '{owner,reception,trainer}'),
  true,
  'el dueño de B es staff de B'
);

-- AC-4
select pg_temp.entrar('00000000-0000-4000-8000-000000000006');
select is(
  public.is_gym_staff('00000000-0000-4000-8000-00000000000a', '{owner,reception,trainer}'),
  false,
  'un socio de A sin rol no es staff de A'
);
select pg_temp.entrar('00000000-0000-4000-8000-000000000007');
select is(
  public.is_gym_staff('00000000-0000-4000-8000-00000000000a', '{owner,reception,trainer}'),
  false,
  'una persona sin gimnasio no es staff de A'
);

-- AC-5 (branch_id nulo ya se prueba en AC-1)
select pg_temp.entrar('00000000-0000-4000-8000-000000000008');
select is(
  public.is_gym_staff('00000000-0000-4000-8000-00000000000a', '{reception}'),
  true,
  'la recepción asignada a una sede es staff de todo el gimnasio'
);

-- AC-6
select pg_temp.entrar('00000000-0000-4000-8000-000000000006');
select is(
  public.is_gym_member('00000000-0000-4000-8000-00000000000a'),
  true,
  'un socio vinculado de A es socio de A'
);
select is(
  public.is_gym_member('00000000-0000-4000-8000-00000000000b'),
  false,
  'un socio de A no es socio de B'
);

-- AC-7
select pg_temp.entrar('00000000-0000-4000-8000-000000000001');
select is(
  public.is_gym_member('00000000-0000-4000-8000-00000000000a'),
  false,
  'el dueño de A sin ficha no es socio'
);
select pg_temp.entrar('00000000-0000-4000-8000-000000000002');
select is(
  public.is_gym_member('00000000-0000-4000-8000-00000000000a'),
  false,
  'la recepción de A sin ficha no es socia'
);
select pg_temp.entrar('00000000-0000-4000-8000-000000000003');
select is(
  public.is_gym_member('00000000-0000-4000-8000-00000000000a'),
  false,
  'el entrenador de A sin ficha no es socio'
);
select pg_temp.entrar('00000000-0000-4000-8000-000000000004');
select is(
  public.is_gym_member('00000000-0000-4000-8000-00000000000a'),
  true,
  'una persona con rol y ficha vinculada en A es socia'
);

-- AC-8
select pg_temp.entrar('00000000-0000-4000-8000-000000000009');
select is(
  public.is_gym_member('00000000-0000-4000-8000-00000000000a'),
  false,
  'una ficha sin vincular con el mismo email no hace socio'
);

-- Caso de borde: cuenta borrada con la sesión aún válida
reset role;
delete from auth.users where id = '00000000-0000-4000-8000-000000000010';
set local role authenticated;
select pg_temp.entrar('00000000-0000-4000-8000-000000000010');
select is(
  public.is_gym_member('00000000-0000-4000-8000-00000000000a'),
  false,
  'al borrar la cuenta deja de ser socia en la misma sesión'
);

-- AC-9: is_gym_member
select pg_temp.entrar('00000000-0000-4000-8000-000000000006');
select is(
  public.is_gym_member(null),
  false,
  'socio de A: gimnasio nulo'
);

-- AC-9: is_gym_staff
select pg_temp.entrar('00000000-0000-4000-8000-000000000001');
select is(
  public.is_gym_staff(gimnasio::uuid, roles::public.gym_role[]),
  esperado,
  'dueño de A: ' || caso
)
from (values
  ('00000000-0000-4000-8000-00000000000a', null, false, 'roles nulo'),
  ('00000000-0000-4000-8000-00000000000a', '{}', false, 'roles vacío'),
  ('00000000-0000-4000-8000-00000000000a', '{null}', false, 'roles con solo un nulo'),
  ('00000000-0000-4000-8000-00000000000a', '{owner,null}', true, 'su rol y un nulo'),
  (null, '{owner,reception,trainer}', false, 'gimnasio nulo'),
  ('00000000-0000-4000-8000-0000000000ff', '{owner,reception,trainer}', false, 'gimnasio inexistente')
) as casos (gimnasio, roles, esperado, caso);

-- AC-11
select pg_temp.entrar('00000000-0000-4000-8000-000000000002');
select is(
  public.is_gym_staff('00000000-0000-4000-8000-00000000000a', '{reception}'),
  true,
  'la recepción de A es staff antes de perder el rol'
);
reset role;
delete from public.gym_staff
where gym_id = '00000000-0000-4000-8000-00000000000a'
  and user_id = '00000000-0000-4000-8000-000000000002';
set local role authenticated;
select is(
  public.is_gym_staff('00000000-0000-4000-8000-00000000000a', '{reception}'),
  false,
  'al borrar el rol deja de ser staff en la misma sesión'
);

-- AC-10
select set_config('request.jwt.claims', '', true);
select is(
  public.is_gym_staff('00000000-0000-4000-8000-00000000000a', '{owner,reception,trainer}'),
  false,
  'authenticated sin sub no es staff de A'
);
select is(
  public.is_gym_member('00000000-0000-4000-8000-00000000000a'),
  false,
  'authenticated sin sub no es socio de A'
);
set local role anon;
select is(
  public.is_gym_staff('00000000-0000-4000-8000-00000000000a', '{owner,reception,trainer}'),
  false,
  'anon sin sub no es staff de A'
);
select is(
  public.is_gym_member('00000000-0000-4000-8000-00000000000a'),
  false,
  'anon sin sub no es socio de A'
);
reset role;

-- AC-12 a AC-14: políticas y permisos temporales, que deshace el rollback.
-- Se quitan antes las políticas reales para que no se sumen a estas.
do $$
declare
  politica record;
begin
  for politica in
    select policyname, tablename from pg_policies
    where schemaname = 'public' and tablename in ('gym_staff', 'members')
  loop
    execute format('drop policy %I on public.%I', politica.policyname, politica.tablename);
  end loop;
end;
$$;
grant select on public.gym_staff, public.members to anon, authenticated;
create policy prueba_staff on public.gym_staff for select
  using (public.is_gym_staff(gym_id, '{owner,reception,trainer}'));
create policy prueba_socios on public.members for select
  using (public.is_gym_member(gym_id));

-- AC-12
set local role authenticated;
select pg_temp.entrar('00000000-0000-4000-8000-000000000001');
select results_eq(
  $$ select gym_id, user_id, role::text from public.gym_staff order by user_id, role $$,
  $$ values
     ('00000000-0000-4000-8000-00000000000a'::uuid, '00000000-0000-4000-8000-000000000001'::uuid, 'owner'),
     ('00000000-0000-4000-8000-00000000000a'::uuid, '00000000-0000-4000-8000-000000000003'::uuid, 'trainer'),
     ('00000000-0000-4000-8000-00000000000a'::uuid, '00000000-0000-4000-8000-000000000004'::uuid, 'owner'),
     ('00000000-0000-4000-8000-00000000000a'::uuid, '00000000-0000-4000-8000-000000000004'::uuid, 'trainer'),
     ('00000000-0000-4000-8000-00000000000a'::uuid, '00000000-0000-4000-8000-000000000008'::uuid, 'reception') $$,
  'con una política que usa is_gym_staff, el dueño de A ve solo el staff de A'
);

-- AC-13: Nora, Omar y Lola son fichas sin vincular
select pg_temp.entrar('00000000-0000-4000-8000-000000000006');
select results_eq(
  $$ select gym_id, first_name from public.members order by first_name $$,
  $$ values
     ('00000000-0000-4000-8000-00000000000a'::uuid, 'Lola'),
     ('00000000-0000-4000-8000-00000000000a'::uuid, 'Nora'),
     ('00000000-0000-4000-8000-00000000000a'::uuid, 'Omar'),
     ('00000000-0000-4000-8000-00000000000a'::uuid, 'Pablo'),
     ('00000000-0000-4000-8000-00000000000a'::uuid, 'Raúl') $$,
  'con una política que usa is_gym_member, un socio de A ve solo las fichas de A'
);

-- AC-14
select set_config('request.jwt.claims', '', true);
set local role anon;
select is_empty(
  $$ select 1 from public.gym_staff $$,
  'anon no ve staff y la política no da error de permisos'
);
select is_empty(
  $$ select 1 from public.members $$,
  'anon no ve socios y la política no da error de permisos'
);
reset role;

select * from finish();
rollback;
