begin;
truncate auth.users, public.gyms cascade; -- Parte sin el seed; el rollback final lo restaura.
select plan(36);

-- 1 Ana, 2 Luis · gimnasios A, B y C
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

-- AC-1
select has_table('public', 'members', 'existe la tabla members');
select set_has(
  $$ select a.attname::text, format_type(a.atttypid, a.atttypmod), a.attnotnull
     from pg_attribute a
     where a.attrelid = to_regclass('public.members') and a.attnum > 0 and not a.attisdropped $$,
  $$ values
     ('id', 'uuid', true),
     ('gym_id', 'uuid', true),
     ('user_id', 'uuid', false),
     ('first_name', 'text', true),
     ('last_name', 'text', true),
     ('phone', 'text', false),
     ('email', 'text', false),
     ('created_at', 'timestamp with time zone', true) $$,
  'members tiene las columnas de la spec'
);
select col_is_pk('public', 'members', 'id', 'la clave primaria de members es id');
select has_index('public', 'members', 'members_user_id_idx', 'user_id', 'user_id está indexada');

-- AC-24, AC-32, AC-33: contacto obligatorio; los vacíos y nulos no cuentan como repetidos
select throws_ok(
  format(
    $$ insert into public.members (gym_id, first_name, last_name, phone, email)
       values ('00000000-0000-4000-8000-00000000000a', 'Eva', 'Ruiz', %L, %L) $$,
    telefono, email
  ),
  '23514',
  'new row for relation "members" violates check constraint "members_contact_required"',
  'se rechaza un socio con teléfono y email ' || caso
)
from (values
  (null, null, 'nulos'),
  ('', '', 'vacíos'),
  ('   ', '   ', 'de solo espacios')
) as casos (telefono, email, caso);
select lives_ok(
  format(
    $$ insert into public.members (gym_id, first_name, last_name, phone, email)
       values ('00000000-0000-4000-8000-00000000000a', 'Eva', 'Ruiz', %L, %L) $$,
    telefono, email
  ),
  'se acepta un socio ' || caso
)
from (values
  ('+53 5000 0001', null, 'con teléfono y email nulo'),
  ('+53 5000 0002', null, 'con teléfono y email nulo, otra vez'),
  ('+53 5000 0003', '', 'con teléfono y email vacío'),
  ('+53 5000 0004', '', 'con teléfono y email vacío, otra vez'),
  (null, 'eva1@example.com', 'con email y teléfono nulo'),
  (null, 'eva2@example.com', 'con email y teléfono nulo, otra vez'),
  ('', 'eva3@example.com', 'con email y teléfono vacío'),
  ('', 'eva4@example.com', 'con email y teléfono vacío, otra vez')
) as casos (telefono, email, caso);

-- AC-25
select throws_ok(
  format(
    $$ insert into public.members (gym_id, first_name, last_name, phone)
       values ('00000000-0000-4000-8000-00000000000a', %L, %L, '+53 5000 0010') $$,
    nombre, apellidos
  ),
  codigo,
  mensaje,
  'se rechaza un socio con ' || caso
)
from (values
  (null, 'Ruiz', '23502',
   'null value in column "first_name" of relation "members" violates not-null constraint', 'nombre nulo'),
  ('Eva', null, '23502',
   'null value in column "last_name" of relation "members" violates not-null constraint', 'apellidos nulos'),
  ('   ', 'Ruiz', '23514',
   'new row for relation "members" violates check constraint "members_names_not_blank"', 'nombre de solo espacios'),
  ('Eva', '   ', '23514',
   'new row for relation "members" violates check constraint "members_names_not_blank"', 'apellidos de solo espacios')
) as casos (nombre, apellidos, codigo, mensaje, caso);

-- AC-26 (varios socios de A con user_id nulo ya se aceptan en AC-24)
select lives_ok(
  $$ insert into public.members (gym_id, user_id, first_name, last_name, phone)
     values ('00000000-0000-4000-8000-00000000000a', '00000000-0000-4000-8000-000000000001',
             'Ana', 'Pérez', '+53 5000 0020') $$,
  'Ana es socia de A con su cuenta'
);
select throws_ok(
  $$ insert into public.members (gym_id, user_id, first_name, last_name, phone)
     values ('00000000-0000-4000-8000-00000000000a', '00000000-0000-4000-8000-000000000001',
             'Ana', 'Pérez', '+53 5000 0021') $$,
  '23505',
  'duplicate key value violates unique constraint "members_gym_id_user_id_key"',
  'una cuenta no tiene dos fichas en el mismo gimnasio'
);
select lives_ok(
  $$ insert into public.members (gym_id, user_id, first_name, last_name, phone)
     values ('00000000-0000-4000-8000-00000000000b', '00000000-0000-4000-8000-000000000001',
             'Ana', 'Pérez', '+53 5000 0020') $$,
  'Ana puede ser también socia de B'
);

-- AC-27
select throws_ok(
  $$ insert into public.members (gym_id, first_name, last_name, phone)
     values ('00000000-0000-4000-8000-0000000000ff', 'Eva', 'Ruiz', '+53 5000 0030') $$,
  '23503',
  'insert or update on table "members" violates foreign key constraint "members_gym_id_fkey"',
  'no hay socio de un gimnasio inexistente'
);
select throws_ok(
  $$ insert into public.members (gym_id, user_id, first_name, last_name, phone)
     values ('00000000-0000-4000-8000-00000000000a', '00000000-0000-4000-8000-0000000000ff',
             'Eva', 'Ruiz', '+53 5000 0030') $$,
  '23503',
  'insert or update on table "members" violates foreign key constraint "members_user_id_fkey"',
  'no hay socio vinculado a una cuenta inexistente'
);

-- AC-32
select lives_ok(
  $$ insert into public.members (gym_id, first_name, last_name, phone)
     values ('00000000-0000-4000-8000-00000000000a', 'Leo', 'Díaz', '+53 5555 1234') $$,
  'se crea en A un socio con teléfono'
);
select throws_ok(
  $$ insert into public.members (gym_id, first_name, last_name, phone)
     values ('00000000-0000-4000-8000-00000000000a', 'Eva', 'Ruiz', '+5355551234') $$,
  '23505',
  'duplicate key value violates unique constraint "members_gym_id_phone_key"',
  'el teléfono no se repite en el mismo gimnasio aunque cambien los espacios'
);
select lives_ok(
  $$ insert into public.members (gym_id, first_name, last_name, phone)
     values ('00000000-0000-4000-8000-00000000000b', 'Leo', 'Díaz', '+5355551234') $$,
  'el mismo teléfono se acepta en otro gimnasio'
);

-- AC-33
select lives_ok(
  $$ insert into public.members (gym_id, first_name, last_name, email)
     values ('00000000-0000-4000-8000-00000000000a', 'Ana', 'Gil', 'ana@example.com') $$,
  'se crea en A un socio con email'
);
select throws_ok(
  $$ insert into public.members (gym_id, first_name, last_name, email)
     values ('00000000-0000-4000-8000-00000000000a', 'Eva', 'Ruiz', ' Ana@Example.com ') $$,
  '23505',
  'duplicate key value violates unique constraint "members_gym_id_email_key"',
  'el email no se repite en el mismo gimnasio aunque cambien mayúsculas y espacios'
);
select lives_ok(
  $$ insert into public.members (gym_id, first_name, last_name, email)
     values ('00000000-0000-4000-8000-00000000000b', 'Ana', 'Gil', ' Ana@Example.com ') $$,
  'el mismo email se acepta en otro gimnasio'
);

-- AC-28
select lives_ok(
  $$ delete from auth.users where id = '00000000-0000-4000-8000-000000000001' $$,
  'se puede borrar la cuenta de una socia sin rol de staff'
);
select results_eq(
  $$ select gym_id, user_id from public.members where first_name = 'Ana' and last_name = 'Pérez' order by gym_id $$,
  $$ values
     ('00000000-0000-4000-8000-00000000000a'::uuid, null::uuid),
     ('00000000-0000-4000-8000-00000000000b'::uuid, null::uuid) $$,
  'sus fichas se conservan sin vínculo'
);

-- AC-29 (socios): C no tiene sedes ni staff, así que solo los socios pueden impedir el borrado
select lives_ok(
  $$ insert into public.members (gym_id, first_name, last_name, phone)
     values ('00000000-0000-4000-8000-00000000000c', 'Leo', 'Díaz', '+53 5000 0040') $$,
  'Leo es socio de C'
);
select throws_ok(
  $$ delete from public.gyms where id = '00000000-0000-4000-8000-00000000000c' $$,
  '23503',
  'update or delete on table "gyms" violates foreign key constraint "members_gym_id_fkey" on table "members"',
  'no se borra un gimnasio con socios'
);

-- AC-1: obligatorios y valores por defecto
select throws_ok(
  $$ insert into public.members (first_name, last_name, phone) values ('Eva', 'Ruiz', '+53 5000 0050') $$,
  '23502',
  'null value in column "gym_id" of relation "members" violates not-null constraint',
  'el socio siempre pertenece a un gimnasio'
);
select is_empty(
  $$ select 1 from public.members where created_at is null $$,
  'created_at se rellena solo'
);

select * from finish();
rollback;
