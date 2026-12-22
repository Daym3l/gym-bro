begin;
truncate auth.users, public.gyms cascade; -- Parte sin el seed; el rollback final lo restaura.
select plan(17);

-- 1 socio de A · 2 dueño de A sin ficha · gimnasios A y B
insert into auth.users (id, email) values
  ('00000000-0000-4000-8000-000000000001', 'pablo@example.com'),
  ('00000000-0000-4000-8000-000000000002', 'ana@example.com');
insert into public.gyms (id, name, slug, accepted_currencies) values
  ('00000000-0000-4000-8000-00000000000a', 'Gimnasio A', 'gimnasio-a', '{CUP}'),
  ('00000000-0000-4000-8000-00000000000b', 'Gimnasio B', 'gimnasio-b', '{CUP}');
insert into public.branches (gym_id, name) values
  ('00000000-0000-4000-8000-00000000000a', 'Sede A1');
insert into public.members (gym_id, user_id, first_name, last_name, email) values
  ('00000000-0000-4000-8000-00000000000a', '00000000-0000-4000-8000-000000000001',
   'Pablo', 'Mora', 'pablo@example.com'),
  ('00000000-0000-4000-8000-00000000000b', '00000000-0000-4000-8000-000000000001',
   'Pablo', 'Mora', 'pablo@example.com');

-- AC-1
select has_column('public', tabla, 'is_active', tabla || ' tiene la columna is_active')
from (values ('members'), ('branches')) as tablas (tabla);
select is(
  (select format('%s, not null %s, default %s',
     format_type(a.atttypid, a.atttypmod), a.attnotnull, pg_get_expr(d.adbin, d.adrelid))
   from pg_attribute as a
   left join pg_attrdef as d on d.adrelid = a.attrelid and d.adnum = a.attnum
   where a.attrelid = to_regclass('public.' || tabla) and a.attname = 'is_active'),
  'boolean, not null t, default true',
  'is_active es boolean not null default true en ' || tabla
)
from (values ('members'), ('branches')) as tablas (tabla);
select results_eq(
  format('select distinct is_active from public.%I', tabla),
  'values (true)',
  'las filas de ' || tabla || ' creadas sin indicar is_active quedan activas'
)
from (values ('members'), ('branches')) as tablas (tabla);

-- AC-2
select is(
  (select prosecdef from pg_proc where oid = to_regprocedure('public.is_gym_member(uuid)')),
  true,
  'is_gym_member sigue siendo security definer'
);
select is(
  (select provolatile::text from pg_proc where oid = to_regprocedure('public.is_gym_member(uuid)')),
  's',
  'is_gym_member sigue siendo stable'
);
select is(
  (select proconfig from pg_proc where oid = to_regprocedure('public.is_gym_member(uuid)')),
  array['search_path=""'],
  'is_gym_member sigue con el search_path vacío'
);
select is(
  has_function_privilege(rol, 'public.is_gym_member(uuid)', 'execute'),
  true,
  rol || ' puede seguir ejecutando is_gym_member'
)
from (values ('anon'), ('authenticated'), ('service_role')) as roles (rol);

select set_config('request.jwt.claims', '{"sub": "00000000-0000-4000-8000-000000000001"}', true);
select is(
  public.is_gym_member('00000000-0000-4000-8000-00000000000a'),
  true,
  'con la ficha activa es socio de A'
);
update public.members set is_active = false where gym_id = '00000000-0000-4000-8000-00000000000a';
select is(
  public.is_gym_member('00000000-0000-4000-8000-00000000000a'),
  false,
  'al desactivar la ficha deja de ser socio de A'
);
select is(
  public.is_gym_member('00000000-0000-4000-8000-00000000000b'),
  true,
  'la ficha desactivada en A no afecta a la de B'
);
update public.members set is_active = true where gym_id = '00000000-0000-4000-8000-00000000000a';
select is(
  public.is_gym_member('00000000-0000-4000-8000-00000000000a'),
  true,
  'al reactivar la ficha vuelve a ser socio de A'
);
select set_config('request.jwt.claims', '{"sub": "00000000-0000-4000-8000-000000000002"}', true);
select is(
  public.is_gym_member('00000000-0000-4000-8000-00000000000a'),
  false,
  'quien no tiene ficha no es socio de A'
);

select * from finish();
rollback;
