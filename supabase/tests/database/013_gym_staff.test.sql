begin;
truncate auth.users, public.gyms cascade; -- Parte sin el seed; el rollback final lo restaura.
select plan(26);

-- 1 Ana, 2 Luis · gimnasios A, B y C · sedes a1 (de A) y b1 (de B)
insert into auth.users (id, email) values
  ('00000000-0000-4000-8000-000000000001', 'ana@example.com'),
  ('00000000-0000-4000-8000-000000000002', 'luis@example.com');
insert into public.profiles (id) values
  ('00000000-0000-4000-8000-000000000001'),
  ('00000000-0000-4000-8000-000000000002')
on conflict (id) do nothing;
insert into public.gyms (id, name, slug, accepted_currencies) values
  ('00000000-0000-4000-8000-00000000000a', 'Gimnasio A', 'gimnasio-a', '{CUP}'),
  ('00000000-0000-4000-8000-00000000000b', 'Gimnasio B', 'gimnasio-b', '{CUP}'),
  ('00000000-0000-4000-8000-00000000000c', 'Gimnasio C', 'gimnasio-c', '{CUP}');
insert into public.branches (id, gym_id, name) values
  ('00000000-0000-4000-8000-0000000000a1', '00000000-0000-4000-8000-00000000000a', 'Sede A1'),
  ('00000000-0000-4000-8000-0000000000b1', '00000000-0000-4000-8000-00000000000b', 'Sede B1');

-- AC-1
select has_table('public', 'gym_staff', 'existe la tabla gym_staff');
select set_has(
  $$ select a.attname::text, format_type(a.atttypid, a.atttypmod), a.attnotnull
     from pg_attribute a
     where a.attrelid = to_regclass('public.gym_staff') and a.attnum > 0 and not a.attisdropped $$,
  $$ values
     ('id', 'uuid', true),
     ('gym_id', 'uuid', true),
     ('user_id', 'uuid', true),
     ('role', 'gym_role', true),
     ('branch_id', 'uuid', false),
     ('created_at', 'timestamp with time zone', true) $$,
  'gym_staff tiene las columnas de la spec'
);
select col_is_pk('public', 'gym_staff', 'id', 'la clave primaria de gym_staff es id');
select has_index(
  'public', 'gym_staff', 'gym_staff_user_id_idx', 'user_id', 'user_id está indexada'
);

-- AC-18
select lives_ok(
  format(
    $$ insert into public.gym_staff (gym_id, user_id, role)
       values ('00000000-0000-4000-8000-00000000000a', '00000000-0000-4000-8000-000000000002', %L) $$,
    rol
  ),
  'se acepta el rol ' || rol
)
from (values ('owner'), ('reception'), ('trainer')) as casos (rol);
select throws_ok(
  $$ insert into public.gym_staff (gym_id, user_id, role)
     values ('00000000-0000-4000-8000-00000000000a', '00000000-0000-4000-8000-000000000001', 'admin') $$,
  '22P02',
  'invalid input value for enum gym_role: "admin"',
  'se rechaza el rol admin'
);
select throws_ok(
  $$ insert into public.gym_staff (gym_id, user_id, role)
     values ('00000000-0000-4000-8000-00000000000a', '00000000-0000-4000-8000-000000000001', null) $$,
  '23502',
  'null value in column "role" of relation "gym_staff" violates not-null constraint',
  'el rol es obligatorio'
);

-- AC-19
select lives_ok(
  $$ insert into public.gym_staff (gym_id, user_id, role)
     values ('00000000-0000-4000-8000-00000000000a', '00000000-0000-4000-8000-000000000001', 'owner') $$,
  'Ana es dueña de A'
);
select throws_ok(
  $$ insert into public.gym_staff (gym_id, user_id, role)
     values ('00000000-0000-4000-8000-00000000000a', '00000000-0000-4000-8000-000000000001', 'owner') $$,
  '23505',
  'duplicate key value violates unique constraint "gym_staff_gym_id_user_id_role_key"',
  'el mismo rol no se repite en el mismo gimnasio'
);
select lives_ok(
  $$ insert into public.gym_staff (gym_id, user_id, role)
     values ('00000000-0000-4000-8000-00000000000a', '00000000-0000-4000-8000-000000000001', 'trainer') $$,
  'Ana puede ser además entrenadora en A'
);
select lives_ok(
  $$ insert into public.gym_staff (gym_id, user_id, role)
     values ('00000000-0000-4000-8000-00000000000b', '00000000-0000-4000-8000-000000000001', 'owner') $$,
  'Ana puede ser también dueña de B'
);

-- AC-20
select throws_ok(
  $$ insert into public.gym_staff (gym_id, user_id, role)
     values ('00000000-0000-4000-8000-0000000000ff', '00000000-0000-4000-8000-000000000001', 'owner') $$,
  '23503',
  'insert or update on table "gym_staff" violates foreign key constraint "gym_staff_gym_id_fkey"',
  'no hay staff de un gimnasio inexistente'
);
select throws_ok(
  $$ insert into public.gym_staff (gym_id, user_id, role)
     values ('00000000-0000-4000-8000-00000000000a', '00000000-0000-4000-8000-0000000000ff', 'owner') $$,
  '23503',
  'insert or update on table "gym_staff" violates foreign key constraint "gym_staff_user_id_fkey"',
  'no hay staff sin perfil'
);

-- AC-21 (branch_id nulo ya se acepta en AC-18 y AC-19)
select throws_ok(
  $$ insert into public.gym_staff (gym_id, user_id, role, branch_id)
     values ('00000000-0000-4000-8000-00000000000a', '00000000-0000-4000-8000-000000000001', 'reception',
             '00000000-0000-4000-8000-0000000000b1') $$,
  '23503',
  'insert or update on table "gym_staff" violates foreign key constraint "gym_staff_branch_fkey"',
  'no se asigna una sede de otro gimnasio'
);
select lives_ok(
  $$ insert into public.gym_staff (gym_id, user_id, role, branch_id)
     values ('00000000-0000-4000-8000-00000000000a', '00000000-0000-4000-8000-000000000001', 'reception',
             '00000000-0000-4000-8000-0000000000a1') $$,
  'se asigna una sede del mismo gimnasio'
);
select col_is_unique(
  'public', 'branches', array['gym_id', 'id'],
  'branches tiene la clave (gym_id, id) que usa la FK compuesta'
);

-- AC-22
select throws_ok(
  $$ delete from auth.users where id = '00000000-0000-4000-8000-000000000001' $$,
  '23503',
  'update or delete on table "profiles" violates foreign key constraint "gym_staff_user_id_fkey" on table "gym_staff"',
  'no se borra la cuenta de una persona con rol de staff'
);
select results_eq(
  $$ select
       (select count(*) from auth.users where id = '00000000-0000-4000-8000-000000000001'),
       (select count(*) from public.profiles where id = '00000000-0000-4000-8000-000000000001'),
       (select count(*) from public.gym_staff where user_id = '00000000-0000-4000-8000-000000000001') $$,
  $$ values (1::bigint, 1::bigint, 4::bigint) $$,
  'la cuenta, el perfil y los roles se conservan'
);

-- AC-23
select throws_ok(
  $$ delete from public.branches where id = '00000000-0000-4000-8000-0000000000a1' $$,
  '23503',
  'update or delete on table "branches" violates foreign key constraint "gym_staff_branch_fkey" on table "gym_staff"',
  'no se borra una sede con staff asignado'
);

-- AC-29 (staff): C no tiene sedes, así que solo el staff puede impedir el borrado
select lives_ok(
  $$ insert into public.gym_staff (gym_id, user_id, role)
     values ('00000000-0000-4000-8000-00000000000c', '00000000-0000-4000-8000-000000000002', 'owner') $$,
  'Luis es dueño de C'
);
select throws_ok(
  $$ delete from public.gyms where id = '00000000-0000-4000-8000-00000000000c' $$,
  '23503',
  'update or delete on table "gyms" violates foreign key constraint "gym_staff_gym_id_fkey" on table "gym_staff"',
  'no se borra un gimnasio con staff'
);

-- AC-1: obligatorios y valores por defecto
select throws_ok(
  format(
    $$ insert into public.gym_staff (gym_id, user_id, role) values (%L, %L, 'owner') $$, gimnasio, persona
  ),
  '23502',
  format('null value in column "%s" of relation "gym_staff" violates not-null constraint', columna),
  columna || ' es obligatorio'
)
from (values
  (null, '00000000-0000-4000-8000-000000000002', 'gym_id'),
  ('00000000-0000-4000-8000-00000000000b', null, 'user_id')
) as casos (gimnasio, persona, columna);
select is_empty(
  $$ select 1 from public.gym_staff where created_at is null $$,
  'created_at se rellena solo'
);

select * from finish();
rollback;
