begin;
truncate auth.users, public.gyms cascade; -- Parte sin el seed; el rollback final lo restaura.
select plan(140);

-- AC-9: 7 actores × 4 operaciones × 5 tablas.
-- 1 sin gimnasio · 2 socio de A · 3 recepción de A · 4 entrenador de A · 5 dueño de A · 6 dueño de B
-- 7 recepción de B · 8 cuenta sin perfil, para que el insert en profiles sea válido
insert into auth.users (id, email) values
  ('00000000-0000-4000-8000-000000000001', 'irene@example.com'),
  ('00000000-0000-4000-8000-000000000002', 'pablo@example.com'),
  ('00000000-0000-4000-8000-000000000003', 'luis@example.com'),
  ('00000000-0000-4000-8000-000000000004', 'eva@example.com'),
  ('00000000-0000-4000-8000-000000000005', 'ana@example.com'),
  ('00000000-0000-4000-8000-000000000006', 'marta@example.com'),
  ('00000000-0000-4000-8000-000000000007', 'raul@example.com'),
  ('00000000-0000-4000-8000-000000000008', 'sofia@example.com');
delete from public.profiles where id = '00000000-0000-4000-8000-000000000008';
insert into public.gyms (id, name, slug, accepted_currencies) values
  ('00000000-0000-4000-8000-00000000000a', 'Gimnasio A', 'gimnasio-a', '{CUP}'),
  ('00000000-0000-4000-8000-00000000000b', 'Gimnasio B', 'gimnasio-b', '{CUP}');
-- A: publicada, sin publicar y publicada pero desactivada · B: publicada y sin publicar
insert into public.branches (id, gym_id, name, location, is_public, is_active) values
  ('00000000-0000-4000-8000-0000000000a1', '00000000-0000-4000-8000-00000000000a', 'Sede A1',
   'POINT(-82.38 23.13)', true, true),
  ('00000000-0000-4000-8000-0000000000a2', '00000000-0000-4000-8000-00000000000a', 'Sede A2',
   null, false, true),
  ('00000000-0000-4000-8000-0000000000a3', '00000000-0000-4000-8000-00000000000a', 'Sede A3',
   'POINT(-82.39 23.13)', true, false),
  ('00000000-0000-4000-8000-0000000000b1', '00000000-0000-4000-8000-00000000000b', 'Sede B1',
   'POINT(-82.40 23.13)', true, true),
  ('00000000-0000-4000-8000-0000000000b2', '00000000-0000-4000-8000-00000000000b', 'Sede B2',
   null, false, true);
insert into public.gym_staff (gym_id, user_id, role) values
  ('00000000-0000-4000-8000-00000000000a', '00000000-0000-4000-8000-000000000005', 'owner'),
  ('00000000-0000-4000-8000-00000000000a', '00000000-0000-4000-8000-000000000003', 'reception'),
  ('00000000-0000-4000-8000-00000000000a', '00000000-0000-4000-8000-000000000004', 'trainer'),
  ('00000000-0000-4000-8000-00000000000b', '00000000-0000-4000-8000-000000000006', 'owner'),
  ('00000000-0000-4000-8000-00000000000b', '00000000-0000-4000-8000-000000000007', 'reception');
-- A: vinculado, sin vincular y desactivado · B: dos sin vincular
insert into public.members (gym_id, user_id, first_name, last_name, email, is_active) values
  ('00000000-0000-4000-8000-00000000000a', '00000000-0000-4000-8000-000000000002',
   'Pablo', 'Mora', 'pablo@example.com', true),
  ('00000000-0000-4000-8000-00000000000a', null, 'Nora', 'Vega', 'nora@example.com', true),
  ('00000000-0000-4000-8000-00000000000a', null, 'Ciro', 'Sosa', 'ciro@example.com', false),
  ('00000000-0000-4000-8000-00000000000b', null, 'Lola', 'Cruz', 'lola@example.com', true),
  ('00000000-0000-4000-8000-00000000000b', null, 'Omar', 'Gil', 'omar@example.com', true);

-- Ejecuta la sentencia como esa persona y la deshace: filas vistas o afectadas, o el error.
create function pg_temp.resultado(rol text, persona uuid, sentencia text) returns text
language plpgsql as $$
declare
  filas bigint;
begin
  perform set_config('request.jwt.claims',
    case when persona is null then '' else json_build_object('sub', persona)::text end, true);
  perform set_config('role', rol, true);
  execute sentencia;
  get diagnostics filas = row_count;
  raise exception using errcode = 'UT001';
exception
  when sqlstate 'UT001' then return filas::text;
  when others then return sqlstate || ' ' || sqlerrm;
end;
$$;

create temp table actores (orden int, nombre text, rol text, persona uuid);
insert into actores values
  (1, 'anónimo', 'anon', null),
  (2, 'sin gimnasio', 'authenticated', '00000000-0000-4000-8000-000000000001'),
  (3, 'socio A', 'authenticated', '00000000-0000-4000-8000-000000000002'),
  (4, 'recepción A', 'authenticated', '00000000-0000-4000-8000-000000000003'),
  (5, 'entrenador A', 'authenticated', '00000000-0000-4000-8000-000000000004'),
  (6, 'dueño A', 'authenticated', '00000000-0000-4000-8000-000000000005'),
  (7, 'dueño B', 'authenticated', '00000000-0000-4000-8000-000000000006');

-- esperado va en el orden de los actores. Un número son filas;
-- P, falta el permiso de tabla o de columna; R, lo rechaza una política.
create temp table matriz (tabla text, operacion text, esperado text[], sentencia text);
insert into matriz values
  ('profiles', 'select', '{P,1,1,1,1,1,1}', 'select id from public.profiles'),
  ('profiles', 'insert', '{P,P,P,P,P,P,P}',
   $$ insert into public.profiles (id) values ('00000000-0000-4000-8000-000000000008') $$),
  ('profiles', 'update', '{P,0,1,0,0,0,0}',
   $$ update public.profiles set first_name = 'Otro' where id = '00000000-0000-4000-8000-000000000002' $$),
  ('profiles', 'delete', '{P,P,P,P,P,P,P}',
   $$ delete from public.profiles where id = '00000000-0000-4000-8000-000000000002' $$);
insert into matriz values
  ('gyms', 'select', '{P,0,1,1,1,1,1}', 'select id from public.gyms'),
  ('gyms', 'insert', '{P,P,P,P,P,P,P}',
   $$ insert into public.gyms (name, slug, accepted_currencies) values ('Nuevo', 'nuevo', '{CUP}') $$),
  ('gyms', 'update', '{P,0,0,0,0,1,0}',
   $$ update public.gyms set name = 'Otro' where id = '00000000-0000-4000-8000-00000000000a' $$),
  ('gyms', 'delete', '{P,P,P,P,P,P,P}',
   $$ delete from public.gyms where id = '00000000-0000-4000-8000-00000000000a' $$);
insert into matriz values
  ('branches', 'select', '{P,2,3,4,4,4,3}', 'select id from public.branches'),
  ('branches', 'insert', '{P,R,R,R,R,1,R}',
   $$ insert into public.branches (gym_id, name) values ('00000000-0000-4000-8000-00000000000a', 'Nueva') $$),
  ('branches', 'update', '{P,0,0,0,0,1,0}',
   $$ update public.branches set name = 'Otra' where id = '00000000-0000-4000-8000-0000000000a1' $$),
  ('branches', 'delete', '{P,P,P,P,P,P,P}',
   $$ delete from public.branches where id = '00000000-0000-4000-8000-0000000000a1' $$);
insert into matriz values
  ('gym_staff', 'select', '{P,0,0,1,1,3,2}', 'select id from public.gym_staff'),
  ('gym_staff', 'insert', '{P,R,R,R,R,1,R}',
   $$ insert into public.gym_staff (gym_id, user_id, role)
      values ('00000000-0000-4000-8000-00000000000a', '00000000-0000-4000-8000-000000000001', 'trainer') $$),
  ('gym_staff', 'update', '{P,0,0,0,0,1,0}',
   $$ update public.gym_staff set role = 'reception'
      where gym_id = '00000000-0000-4000-8000-00000000000a'
        and user_id = '00000000-0000-4000-8000-000000000004' $$),
  ('gym_staff', 'delete', '{P,0,0,0,0,1,0}',
   $$ delete from public.gym_staff
      where gym_id = '00000000-0000-4000-8000-00000000000a'
        and user_id = '00000000-0000-4000-8000-000000000004' $$);
insert into matriz values
  ('members', 'select', '{P,0,1,3,0,3,2}', 'select id from public.members'),
  ('members', 'insert', '{P,R,R,1,R,1,R}',
   $$ insert into public.members (gym_id, first_name, last_name, phone)
      values ('00000000-0000-4000-8000-00000000000a', 'Rita', 'León', '+53 5000 0001') $$),
  ('members', 'update', '{P,0,0,1,0,1,0}',
   $$ update public.members set last_name = 'Otro'
      where gym_id = '00000000-0000-4000-8000-00000000000a'
        and user_id = '00000000-0000-4000-8000-000000000002' $$),
  ('members', 'delete', '{P,P,P,P,P,P,P}',
   $$ delete from public.members
      where gym_id = '00000000-0000-4000-8000-00000000000a'
        and user_id = '00000000-0000-4000-8000-000000000002' $$);

-- Se compara también el mensaje: así una denegación no pasa por el motivo equivocado.
select is(
  pg_temp.resultado(a.rol, a.persona, m.sentencia),
  case m.esperado[a.orden]
    when 'P' then '42501 permission denied for table ' || m.tabla
    when 'R' then format('42501 new row violates row-level security policy for table "%s"', m.tabla)
    else m.esperado[a.orden]
  end,
  format('%s · %s · %s', m.tabla, m.operacion, a.nombre)
)
from matriz as m cross join actores as a;

select * from finish();
rollback;
