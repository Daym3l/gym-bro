begin;
truncate auth.users, public.gyms cascade; -- Parte sin el seed; el rollback final lo restaura.
select plan(34);

-- AC-6
select is_empty(
  $$ select tablename from pg_tables where schemaname = 'public' and not rowsecurity $$,
  'todas las tablas de public tienen RLS activada'
);

-- AC-7: RLS no se aplica a TRUNCATE. REFERENCES también se puede conceder por columna.
select is_empty(
  format(
    $$ select tablename, permiso
       from pg_tables, unnest(array['TRUNCATE', 'REFERENCES', 'TRIGGER', 'MAINTAIN']) as permiso
       where schemaname = 'public'
         and case permiso
           when 'REFERENCES' then
             has_any_column_privilege(%1$L, format('public.%%I', tablename)::regclass, permiso)
           else has_table_privilege(%1$L, format('public.%%I', tablename)::regclass, permiso)
         end $$,
    rol
  ),
  rol || ' no tiene TRUNCATE, REFERENCES, TRIGGER ni MAINTAIN en ninguna tabla'
)
from (values ('anon'), ('authenticated')) as roles (rol);

-- AC-8: columnas de cada tabla al escribir la spec. Una columna posterior no cambia estos resultados.
create temp table columnas (tabla text, columna text);
insert into columnas
select tabla, unnest(lista)
from (values
  ('profiles', '{id,first_name,last_name,height_m,created_at}'::text[]),
  ('gyms', '{id,name,slug,timezone,accepted_currencies,created_at}'),
  ('branches', '{id,gym_id,name,address,municipality,province,location,opening_hours,is_public,is_active,created_at}'),
  ('gym_staff', '{id,gym_id,user_id,role,branch_id,created_at}'),
  ('members', '{id,gym_id,user_id,first_name,last_name,phone,email,is_active,created_at}')
) as tablas (tabla, lista);

-- AC-8: columnas que permite cada operación
select is(
  array(
    select columna from columnas
    where columnas.tabla = casos.tabla
      and has_column_privilege(rol, 'public.' || casos.tabla, columna, operacion)
    order by columna
  ),
  array(select unnest(esperado) order by 1),
  format('%s: %s permite a %s exactamente las columnas previstas', tabla, operacion, rol)
)
from (values
  ('profiles', 'select', 'anon', '{}'::text[]),
  ('profiles', 'insert', 'anon', '{}'),
  ('profiles', 'update', 'anon', '{}'),
  ('profiles', 'select', 'authenticated', '{id,first_name,last_name,height_m,created_at}'),
  ('profiles', 'insert', 'authenticated', '{}'),
  ('profiles', 'update', 'authenticated', '{first_name,last_name,height_m}'),
  ('gyms', 'select', 'anon', '{}'),
  ('gyms', 'insert', 'anon', '{}'),
  ('gyms', 'update', 'anon', '{}'),
  ('gyms', 'select', 'authenticated', '{id,name,slug,timezone,accepted_currencies,created_at}'),
  ('gyms', 'insert', 'authenticated', '{}'),
  ('gyms', 'update', 'authenticated', '{name,timezone,accepted_currencies}'),
  ('branches', 'select', 'anon', '{}'),
  ('branches', 'insert', 'anon', '{}'),
  ('branches', 'update', 'anon', '{}'),
  ('branches', 'select', 'authenticated',
   '{id,gym_id,name,address,municipality,province,location,opening_hours,is_public,is_active,created_at}'),
  ('branches', 'insert', 'authenticated',
   '{gym_id,name,address,municipality,province,location,opening_hours,is_public}'),
  ('branches', 'update', 'authenticated',
   '{name,address,municipality,province,location,opening_hours,is_public,is_active}'),
  ('gym_staff', 'select', 'anon', '{}'),
  ('gym_staff', 'insert', 'anon', '{}'),
  ('gym_staff', 'update', 'anon', '{}'),
  ('gym_staff', 'select', 'authenticated', '{id,gym_id,user_id,role,branch_id,created_at}'),
  ('gym_staff', 'insert', 'authenticated', '{gym_id,user_id,role,branch_id}'),
  ('gym_staff', 'update', 'authenticated', '{role,branch_id}'),
  ('members', 'select', 'anon', '{}'),
  ('members', 'insert', 'anon', '{}'),
  ('members', 'update', 'anon', '{}'),
  ('members', 'select', 'authenticated',
   '{id,gym_id,user_id,first_name,last_name,phone,email,is_active,created_at}'),
  ('members', 'insert', 'authenticated', '{gym_id,first_name,last_name,phone,email}'),
  ('members', 'update', 'authenticated', '{first_name,last_name,phone,email,is_active}')
) as casos (tabla, operacion, rol, esperado);

-- AC-8: un permiso sobre la tabla entera abriría también las columnas futuras.
-- delete no admite columnas: es el único que se concede así.
select results_eq(
  $$ select t.tabla, permiso, rol
     from (select distinct tabla from columnas) as t,
       unnest(array['select', 'insert', 'update', 'delete']) as permiso,
       unnest(array['anon', 'authenticated']) as rol
     where has_table_privilege(rol, 'public.' || t.tabla, permiso)
     order by 1, 2, 3 $$,
  $$ values ('gym_staff', 'delete', 'authenticated') $$,
  'el único permiso sobre una tabla entera es delete en gym_staff'
);

select * from finish();
rollback;
