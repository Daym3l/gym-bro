begin;
truncate auth.users, public.gyms cascade; -- Parte sin el seed; el rollback final lo restaura.
select plan(23);

insert into public.gyms (id, name, slug, accepted_currencies) values
  ('00000000-0000-4000-8000-00000000000a', 'Gimnasio A', 'gimnasio-a', '{CUP}');

-- AC-1, AC-14
select has_table('public', 'branches', 'existe la tabla branches');
select set_has(
  $$ select a.attname::text, replace(format_type(a.atttypid, a.atttypmod), 'extensions.', ''), a.attnotnull
     from pg_attribute a
     where a.attrelid = to_regclass('public.branches') and a.attnum > 0 and not a.attisdropped $$,
  $$ values
     ('id', 'uuid', true),
     ('gym_id', 'uuid', true),
     ('name', 'text', true),
     ('address', 'text', false),
     ('municipality', 'text', false),
     ('province', 'text', false),
     ('location', 'geography(Point,4326)', false),
     ('opening_hours', 'text', false),
     ('is_public', 'boolean', true),
     ('created_at', 'timestamp with time zone', true) $$,
  'branches tiene las columnas de la spec y location es geography(Point,4326)'
);
select col_is_pk('public', 'branches', 'id', 'la clave primaria de branches es id');

-- AC-14
select has_index(
  'public', 'branches', 'branches_location_idx', 'location', 'location está indexada'
);
select index_is_type(
  'public', 'branches', 'branches_location_idx', 'gist', 'el índice de location es GIST'
);

-- AC-13
select throws_ok(
  $$ insert into public.branches (gym_id, name)
     values ('00000000-0000-4000-8000-0000000000ff', 'Sede') $$,
  '23503',
  'insert or update on table "branches" violates foreign key constraint "branches_gym_id_fkey"',
  'no hay sede de un gimnasio inexistente'
);
select throws_ok(
  $$ insert into public.branches (gym_id, name) values (null, 'Sede') $$,
  '23502',
  'null value in column "gym_id" of relation "branches" violates not-null constraint',
  'la sede siempre pertenece a un gimnasio'
);

-- AC-15, AC-16
select lives_ok(
  $$ insert into public.branches (gym_id, name)
     values ('00000000-0000-4000-8000-00000000000a', 'Sin ubicación') $$,
  'se acepta una sede no pública sin ubicación'
);
select results_eq(
  $$ select is_public, created_at is not null from public.branches where name = 'Sin ubicación' $$,
  $$ values (false, true) $$,
  'la sede no es pública por defecto y created_at se rellena solo'
);
select throws_ok(
  $$ insert into public.branches (gym_id, name, is_public)
     values ('00000000-0000-4000-8000-00000000000a', 'Pública', true) $$,
  '23514',
  'new row for relation "branches" violates check constraint "branches_public_has_location"',
  'se rechaza una sede pública sin ubicación'
);
select lives_ok(
  $$ insert into public.branches (gym_id, name, is_public, location)
     values ('00000000-0000-4000-8000-00000000000a', 'Pública', true,
             extensions.st_makepoint(-82.38, 23.13)::extensions.geography) $$,
  'se acepta una sede pública con ubicación'
);

-- AC-17
select throws_ok(
  $$ insert into public.branches (gym_id, name)
     values ('00000000-0000-4000-8000-00000000000a', '   ') $$,
  '23514',
  'new row for relation "branches" violates check constraint "branches_name_not_blank"',
  'se rechaza un nombre de solo espacios'
);
select throws_ok(
  $$ insert into public.branches (gym_id, name)
     values ('00000000-0000-4000-8000-00000000000a', null) $$,
  '23502',
  'null value in column "name" of relation "branches" violates not-null constraint',
  'el nombre es obligatorio'
);

-- AC-31
select lives_ok(
  format(
    $$ insert into public.branches (gym_id, name, opening_hours)
       values ('00000000-0000-4000-8000-00000000000a', 'Con horario', %L) $$,
    horario
  ),
  'se acepta el horario ' || coalesce(horario, 'nulo')
)
from (values
  ('Mo-Fr 06:00-21:00'),
  ('Mo-Fr 06:00-12:00,14:00-21:00; Sa 08:00-13:00'),
  ('Mo,We,Fr 06:00-24:00'),
  (null)
) as casos (horario);
select throws_ok(
  format(
    $$ insert into public.branches (gym_id, name, opening_hours)
       values ('00000000-0000-4000-8000-00000000000a', 'Con horario', %L) $$,
    horario
  ),
  '23514',
  'new row for relation "branches" violates check constraint "branches_opening_hours_format"',
  'se rechaza el horario «' || horario || '»'
)
from (values
  ('L-V 6:00-21:00'),
  ('Mo-Fr 6:00-21:00'),
  ('Mo-Fr 25:00-26:00'),
  ('Mo-Fr'),
  ('')
) as casos (horario);

-- AC-29 (sedes)
select throws_ok(
  $$ delete from public.gyms where id = '00000000-0000-4000-8000-00000000000a' $$,
  '23503',
  'update or delete on table "gyms" violates foreign key constraint "branches_gym_id_fkey" on table "branches"',
  'no se borra un gimnasio con sedes'
);

select * from finish();
rollback;
