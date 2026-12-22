-- Comprueba el seed que cargó `pnpm db:reset`: a diferencia de los demás tests, no vacía nada.
-- Si falla tras cambiar los datos a mano, `pnpm db:reset` vuelve al estado inicial.
begin;
select plan(23);

-- Solo las filas del seed: cada tipo tiene su prefijo de id.
create temp view cuentas as select * from auth.users where id::text like 'a0000000-%';
create temp view identidades as select * from auth.identities where user_id::text like 'a0000000-%';
create temp view perfiles as select * from public.profiles where id::text like 'a0000000-%';
create temp view gimnasios as select * from public.gyms where id::text like 'b0000000-%';
create temp view sedes as select * from public.branches where id::text like 'c0000000-%';
create temp view personal as select * from public.gym_staff where id::text like 'd0000000-%';
create temp view fichas as select * from public.members where id::text like 'e0000000-%';

-- AC-1
select is((select count(*) from gimnasios), 2::bigint, 'hay 2 gimnasios');
select is(
  (select format('%s públicas, %s no pública', count(*) filter (where is_public), count(*) filter (where not is_public))
   from sedes),
  '2 públicas, 1 no pública',
  'hay 3 sedes, una de ellas sin publicar'
);
select is(
  (select string_agg(distinct role::text, ', ' order by role::text) from personal),
  'owner, reception, trainer',
  'hay personal con los tres roles'
);
select is(
  (select format('%s fichas, %s sin cuenta', count(*), count(*) filter (where user_id is null)) from fichas),
  '10 fichas, 3 sin cuenta',
  'hay 10 fichas de socio, 3 de ellas sin cuenta'
);
select results_eq(
  $$ select name, slug, accepted_currencies::text, timezone from gimnasios order by slug $$,
  $$ values
    ('Gimnasio Demo', 'demo', '{CUP,USD,EUR}', 'America/Havana'),
    ('Gimnasio Ejemplo', 'ejemplo', '{CUP}', 'America/Havana') $$,
  'los gimnasios son los previstos'
);
select results_eq(
  $$ select s.name, g.slug, s.municipality, s.province, extensions.st_astext(s.location), s.opening_hours,
       s.is_public, s.is_active
     from sedes as s join gimnasios as g on g.id = s.gym_id order by s.name collate "C" $$,
  $$ values
    ('Sede Centro', 'demo', 'Centro Habana', 'La Habana', 'POINT(-82.366 23.136)',
      'Mo-Fr 06:00-21:00; Sa 08:00-13:00', true, true),
    ('Sede Matanzas', 'ejemplo', 'Matanzas', 'Matanzas', 'POINT(-81.577 23.041)',
      'Mo-Fr 06:00-12:00,15:00-21:00', true, true),
    ('Sede Playa', 'demo', 'Playa', 'La Habana', 'POINT(-82.44 23.1)', null, false, true) $$,
  'las sedes son las previstas'
);

-- AC-2
select results_eq(
  $$ select email::text from cuentas order by email::text collate "C" $$,
  $$ values
    ('duena.demo@example.com'),
    ('dueno.ejemplo@example.com'),
    ('entrenador.demo@example.com'),
    ('recepcion.demo@example.com'),
    ('socio.ambos@example.com'),
    ('socio.demo@example.com'),
    ('socio.ejemplo@example.com'),
    ('socio.inactivo@example.com'),
    ('socio.sinnombre@example.com') $$,
  'las cuentas son las previstas'
);
select results_eq(
  $$ select c.email::text, g.slug, p.role::text, s.name
     from personal as p
     left join cuentas as c on c.id = p.user_id
     left join gimnasios as g on g.id = p.gym_id
     left join sedes as s on s.id = p.branch_id
     order by c.email::text collate "C", p.role::text collate "C" $$,
  $$ values
    ('duena.demo@example.com', 'demo', 'owner', null),
    ('dueno.ejemplo@example.com', 'ejemplo', 'owner', null),
    ('dueno.ejemplo@example.com', 'ejemplo', 'trainer', null),
    ('entrenador.demo@example.com', 'demo', 'trainer', null),
    ('recepcion.demo@example.com', 'demo', 'reception', 'Sede Centro') $$,
  'cada persona del personal tiene su gimnasio, su rol y su sede'
);
select results_eq(
  $$ select g.slug, f.first_name || ' ' || f.last_name, c.email::text, f.phone is not null, f.email, f.is_active
     from fichas as f
     left join cuentas as c on c.id = f.user_id
     left join gimnasios as g on g.id = f.gym_id
     order by g.slug, f.first_name collate "C" $$,
  $$ values
    ('demo', 'Celia Prueba', null, false, 'sincuenta.demo@example.com', true),
    ('demo', 'Iván Prueba', 'socio.inactivo@example.com', true, null, false),
    ('demo', 'Nora Prueba', 'socio.sinnombre@example.com', false, 'socio.sinnombre@example.com', true),
    ('demo', 'Pablo Prueba', 'socio.demo@example.com', true, 'socio.demo@example.com', true),
    ('demo', 'Sonia Prueba', 'socio.ambos@example.com', true, 'socio.ambos@example.com', true),
    ('demo', 'Tomás Prueba', null, true, null, true),
    ('ejemplo', 'Elsa Prueba', 'socio.ejemplo@example.com', true, 'socio.ejemplo@example.com', true),
    ('ejemplo', 'Ernesto Prueba', 'entrenador.demo@example.com', false, 'entrenador.demo@example.com', true),
    ('ejemplo', 'Omar Prueba', null, true, 'sincuenta.ejemplo@example.com', true),
    ('ejemplo', 'Sonia Prueba', 'socio.ambos@example.com', true, 'socio.ambos@example.com', true) $$,
  'cada ficha tiene su gimnasio, su cuenta, su contacto y su estado'
);

-- AC-3
select is(
  (select string_agg(r.branch_name, ' · ' order by r.ordinality)
   from public.nearby_branches(23.13, -82.38, radio) with ordinality as r
   where r.branch_id::text like 'c0000000-%'),
  esperado,
  format('desde La Habana, con radio %s', radio)
)
from (values (30, 'Sede Centro'), (100, 'Sede Centro · Sede Matanzas')) as casos (radio, esperado);

-- AC-4: el total evita que la comprobación pase sin datos.
select is(
  (select format('%s de %s', count(*) filter (where correo like '%@example.com'), count(*))
   from (select email::text from cuentas union all select email from fichas where email is not null) as c (correo)),
  '17 de 17',
  'todos los correos de cuentas y fichas son de example.com'
);
select is(
  (select format('%s de %s', count(*) filter (where phone ~ '^\+53 0000 [0-9]{4}$'), count(*))
   from fichas where phone is not null),
  '7 de 7',
  'todos los teléfonos son ficticios'
);

-- AC-5
select is(
  (select count(*) from cuentas
   where instance_id = '00000000-0000-0000-0000-000000000000' and aud = 'authenticated' and role = 'authenticated'),
  9::bigint,
  'las 9 cuentas tienen la instancia, el aud y el rol que espera Auth'
);
select is(
  (select count(*) from cuentas
   where email_confirmed_at is not null and created_at is not null and updated_at is not null),
  9::bigint,
  'las 9 cuentas tienen el correo confirmado y sus fechas'
);
select is(
  (select count(*) from cuentas where raw_app_meta_data = '{"provider": "email", "providers": ["email"]}'),
  9::bigint,
  'las 9 cuentas entran por correo'
);
select is(
  (select count(*) from cuentas
   where confirmation_token = '' and recovery_token = '' and email_change = '' and email_change_token_new = ''
     and email_change_token_current = '' and phone_change = '' and phone_change_token = ''
     and reauthentication_token = ''),
  9::bigint,
  'ningún campo de token es nulo: el servicio de Auth no sabe leerlos'
);
select is(
  (select format('%s cuentas, %s con contraseña', count(*), count(*) filter (where encrypted_password <> ''))
   from cuentas),
  '9 cuentas, 0 con contraseña',
  'ninguna cuenta tiene contraseña'
);
select is(
  (select format('%s identidades de %s cuentas', count(*), count(distinct user_id)) from identidades),
  '9 identidades de 9 cuentas',
  'cada cuenta tiene una sola identidad'
);
select is(
  (select count(*) from identidades as i join cuentas as c on c.id = i.user_id
   where i.provider = 'email' and i.provider_id = c.id::text and i.email = c.email
     and i.identity_data = jsonb_build_object('sub', c.id, 'email', c.email, 'email_verified', true)),
  9::bigint,
  'las 9 identidades son de correo y coinciden con su cuenta'
);
select is(
  (select count(*) from identidades
   where last_sign_in_at is not null and created_at is not null and updated_at is not null),
  9::bigint,
  'las 9 identidades tienen sus fechas'
);

-- AC-6
select results_eq(
  $$ select c.email::text, p.first_name, p.last_name
     from cuentas as c join perfiles as p on p.id = c.id order by c.email::text collate "C" $$,
  $$ values
    ('duena.demo@example.com', 'Dalia', 'Prueba'),
    ('dueno.ejemplo@example.com', 'Darío', 'Prueba'),
    ('entrenador.demo@example.com', 'Ernesto', 'Prueba'),
    ('recepcion.demo@example.com', 'Rita', 'Prueba'),
    ('socio.ambos@example.com', 'Sonia', 'Prueba'),
    ('socio.demo@example.com', 'Pablo', 'Prueba'),
    ('socio.ejemplo@example.com', 'Elsa', 'Prueba'),
    ('socio.inactivo@example.com', 'Iván', 'Prueba'),
    ('socio.sinnombre@example.com', null, null) $$,
  'cada cuenta tiene su perfil con su nombre, y uno no tiene nombre'
);
select is(
  (select count(*) from cuentas as c join perfiles as p on p.id = c.id
   where (p.first_name, p.last_name) is not distinct from
     (c.raw_user_meta_data ->> 'given_name', c.raw_user_meta_data ->> 'family_name')),
  9::bigint,
  'los nombres de los perfiles son los de los metadatos de la cuenta'
);

select * from finish();
rollback;
