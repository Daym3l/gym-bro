begin;
truncate auth.users, public.gyms cascade; -- Parte sin el seed; el rollback final lo restaura.
select plan(29);

-- AC-1
select has_table('public', 'gyms', 'existe la tabla gyms');
select set_has(
  $$ select a.attname::text, format_type(a.atttypid, a.atttypmod), a.attnotnull
     from pg_attribute a
     where a.attrelid = to_regclass('public.gyms') and a.attnum > 0 and not a.attisdropped $$,
  $$ values
     ('id', 'uuid', true),
     ('name', 'text', true),
     ('slug', 'text', true),
     ('timezone', 'text', true),
     ('accepted_currencies', 'currency[]', true),
     ('created_at', 'timestamp with time zone', true) $$,
  'gyms tiene las columnas de la spec'
);
select col_is_pk('public', 'gyms', 'id', 'la clave primaria de gyms es id');
select enum_has_labels('public', 'currency', array['CUP', 'USD', 'EUR'], 'currency admite CUP, USD y EUR');

-- AC-4
select lives_ok(
  $$ insert into public.gyms (name, slug, accepted_currencies) values ('Demo', 'demo', '{CUP}') $$,
  'se crea un gimnasio con slug demo'
);
select throws_ok(
  $$ insert into public.gyms (name, slug, accepted_currencies) values ('Otro', 'demo', '{CUP}') $$,
  '23505',
  'duplicate key value violates unique constraint "gyms_slug_key"',
  'el slug no se puede repetir'
);

-- AC-5
select throws_ok(
  format($$ insert into public.gyms (name, slug, accepted_currencies) values ('Demo', %L, '{CUP}') $$, slug),
  '23514',
  'new row for relation "gyms" violates check constraint "gyms_slug_format"',
  'se rechaza un slug ' || caso
)
from (values
  ('', 'vacío'),
  ('Gym-Bro', 'con mayúsculas'),
  ('gym bro', 'con espacios'),
  ('músculo', 'con tildes'),
  ('-gym', 'con guion al inicio'),
  ('gym-', 'con guion al final')
) as casos (slug, caso);
select lives_ok(
  $$ insert into public.gyms (name, slug, accepted_currencies) values ('Gym Bro', 'gym-bro-1', '{CUP}') $$,
  'se acepta el slug gym-bro-1'
);

-- AC-6
select is(
  (select timezone from public.gyms where name = 'Demo' and slug = 'demo'),
  'America/Havana',
  'la zona horaria por defecto es America/Havana'
);
select throws_ok(
  $$ insert into public.gyms (name, slug, accepted_currencies, timezone)
     values ('Demo', 'zona-marte', '{CUP}', 'Marte/Olimpo') $$,
  '22023',
  'time zone "Marte/Olimpo" not recognized',
  'se rechaza una zona horaria desconocida'
);
select throws_ok(
  $$ insert into public.gyms (name, slug, accepted_currencies, timezone)
     values ('Demo', 'zona-vacia', '{CUP}', '') $$,
  '23514',
  'new row for relation "gyms" violates check constraint "gyms_timezone_valid"',
  'se rechaza una zona horaria vacía'
);

-- AC-7
select lives_ok(
  format($$ insert into public.gyms (name, slug, accepted_currencies) values ('Demo', %L, %L) $$, slug, monedas),
  'se aceptan las monedas ' || monedas
)
from (values
  ('moneda-cup', '{CUP}'),
  ('moneda-usd', '{USD}'),
  ('moneda-eur', '{EUR}'),
  ('moneda-todas', '{CUP,USD,EUR}')
) as casos (slug, monedas);
select throws_ok(
  format($$ insert into public.gyms (name, slug, accepted_currencies) values ('Demo', 'moneda-mala', %L) $$, monedas),
  '23514',
  'new row for relation "gyms" violates check constraint "gyms_currencies_valid"',
  'se rechazan las monedas ' || caso
)
from (values
  ('{}', 'vacías'),
  ('{CUP,CUP}', 'repetidas'),
  ('{NULL}', 'con solo un elemento nulo'),
  ('{CUP,NULL}', 'con un elemento nulo entre otros')
) as casos (monedas, caso);
select throws_ok(
  $$ insert into public.gyms (name, slug, accepted_currencies) values ('Demo', 'moneda-mlc', '{MLC}') $$,
  '22P02',
  'invalid input value for enum currency: "MLC"',
  'se rechaza la moneda MLC'
);
select throws_ok(
  $$ insert into public.gyms (name, slug) values ('Demo', 'sin-monedas') $$,
  '23502',
  'null value in column "accepted_currencies" of relation "gyms" violates not-null constraint',
  'las monedas son obligatorias'
);

-- AC-8
select throws_ok(
  $$ insert into public.gyms (name, slug, accepted_currencies) values ('   ', 'sin-nombre', '{CUP}') $$,
  '23514',
  'new row for relation "gyms" violates check constraint "gyms_name_not_blank"',
  'se rechaza un nombre de solo espacios'
);

-- AC-1: obligatorios sin valor por defecto
select throws_ok(
  $$ insert into public.gyms (slug, accepted_currencies) values ('nombre-nulo', '{CUP}') $$,
  '23502',
  'null value in column "name" of relation "gyms" violates not-null constraint',
  'el nombre es obligatorio'
);
select isnt(
  (select created_at from public.gyms where name = 'Demo' and slug = 'demo'),
  null,
  'created_at se rellena solo'
);

select * from finish();
rollback;
