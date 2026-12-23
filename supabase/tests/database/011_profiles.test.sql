begin;
truncate auth.users, public.gyms cascade; -- Parte sin el seed; el rollback final lo restaura.
select plan(18);

insert into auth.users (id, email) values
  ('00000000-0000-4000-8000-000000000001', 'ana@example.com'),
  ('00000000-0000-4000-8000-000000000002', 'luis@example.com');

-- AC-1
select has_table('public', 'profiles', 'existe la tabla profiles');
select set_has(
  $$ select a.attname::text, format_type(a.atttypid, a.atttypmod), a.attnotnull
     from pg_attribute a
     where a.attrelid = to_regclass('public.profiles') and a.attnum > 0 and not a.attisdropped $$,
  $$ values
     ('id', 'uuid', true),
     ('first_name', 'text', false),
     ('last_name', 'text', false),
     ('height_m', 'numeric(3,2)', false),
     ('created_at', 'timestamp with time zone', true) $$,
  'profiles tiene las columnas de la spec'
);
select col_is_pk('public', 'profiles', 'id', 'la clave primaria de profiles es id');

-- AC-10
select lives_ok(
  $$ insert into public.profiles (id) values
     ('00000000-0000-4000-8000-000000000001'), ('00000000-0000-4000-8000-000000000002')
     on conflict (id) do nothing $$,
  'se crea un perfil solo con el id del usuario'
);
select results_eq(
  $$ select first_name, last_name, height_m from public.profiles
     where id = '00000000-0000-4000-8000-000000000001' $$,
  $$ values (null::text, null::text, null::numeric) $$,
  'el perfil admite nombre, apellidos y estatura nulos'
);
select isnt(
  (select created_at from public.profiles where id = '00000000-0000-4000-8000-000000000001'),
  null,
  'created_at se rellena solo'
);

-- AC-9
select throws_ok(
  $$ insert into public.profiles (id) values ('00000000-0000-4000-8000-0000000000ff') $$,
  '23503',
  'insert or update on table "profiles" violates foreign key constraint "profiles_id_fkey"',
  'no hay perfil sin usuario en auth.users'
);
select throws_ok(
  $$ insert into public.profiles (id) values ('00000000-0000-4000-8000-000000000001') $$,
  '23505',
  'duplicate key value violates unique constraint "profiles_pkey"',
  'un usuario tiene un solo perfil'
);

-- AC-11
select lives_ok(
  format(
    $$ update public.profiles set height_m = %s where id = '00000000-0000-4000-8000-000000000001' $$,
    estatura
  ),
  'se acepta la estatura ' || estatura
)
from (values ('0.50'), ('1.78'), ('3.00')) as casos (estatura);
select is(
  (select height_m from public.profiles where id = '00000000-0000-4000-8000-000000000001'),
  3.00,
  'la estatura queda guardada'
);
select throws_ok(
  format(
    $$ update public.profiles set height_m = %s where id = '00000000-0000-4000-8000-000000000001' $$,
    estatura
  ),
  '23514',
  'new row for relation "profiles" violates check constraint "profiles_height_m_range"',
  'se rechaza la estatura ' || estatura
)
from (values ('0.49'), ('3.01')) as casos (estatura);
select throws_ok(
  $$ update public.profiles set height_m = 178 where id = '00000000-0000-4000-8000-000000000001' $$,
  '22003',
  'numeric field overflow',
  'se rechaza la estatura en centímetros'
);

-- AC-12
select lives_ok(
  $$ delete from auth.users where id = '00000000-0000-4000-8000-000000000001' $$,
  'se puede borrar la cuenta de una persona sin rol de staff'
);
select is_empty(
  $$ select 1 from public.profiles where id = '00000000-0000-4000-8000-000000000001' $$,
  'al borrar la cuenta desaparece su perfil'
);
select isnt_empty(
  $$ select 1 from public.profiles where id = '00000000-0000-4000-8000-000000000002' $$,
  'los demás perfiles se conservan'
);

select * from finish();
rollback;
