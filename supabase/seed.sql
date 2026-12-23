-- Datos de prueba, todos ficticios. Solo para la base local: los carga `pnpm db:reset`.
-- Nunca en remoto: ni `supabase db push --include-seed` ni `supabase db reset` contra otra base.
-- Quién es quién y cómo entrar: docs/desarrollo.md, «Datos de prueba».

-- En una transacción: si la protección salta, no se inserta nada, aunque psql siga tras un error.
begin;

-- Protege una base en uso, pero no una vacía: desde SQL no hay forma fiable de saber si es la local.
do $$
begin
  if exists (select 1 from auth.users) or exists (select 1 from public.gyms) then
    raise exception 'seed.sql solo se carga en una base local vacía, y esta ya tiene cuentas o gimnasios';
  end if;
end;
$$;

-- Personas. El trigger on_auth_user_created crea sus perfiles.
-- Sin contraseña: solo se entra por correo. Los campos de token van vacíos y nunca nulos, porque el servicio
-- de Auth no sabe leerlos nulos y el login daría un error 500.
insert into auth.users (
  instance_id, id, aud, role, email, email_confirmed_at, created_at, updated_at,
  raw_app_meta_data, raw_user_meta_data,
  confirmation_token, recovery_token, email_change, email_change_token_new, email_change_token_current,
  phone_change, phone_change_token, reauthentication_token
)
select
  '00000000-0000-0000-0000-000000000000', id::uuid, 'authenticated', 'authenticated', correo, now(), now(), now(),
  '{"provider": "email", "providers": ["email"]}',
  jsonb_strip_nulls(jsonb_build_object('given_name', nombre, 'family_name', apellidos)),
  '', '', '', '', '', '', '', ''
from (values
  ('a0000000-0000-4000-8000-000000000001', 'duena.demo@example.com', 'Dalia', 'Prueba'),
  ('a0000000-0000-4000-8000-000000000002', 'recepcion.demo@example.com', 'Rita', 'Prueba'),
  ('a0000000-0000-4000-8000-000000000003', 'entrenador.demo@example.com', 'Ernesto', 'Prueba'),
  ('a0000000-0000-4000-8000-000000000004', 'dueno.ejemplo@example.com', 'Darío', 'Prueba'),
  ('a0000000-0000-4000-8000-000000000005', 'socio.demo@example.com', 'Pablo', 'Prueba'),
  ('a0000000-0000-4000-8000-000000000006', 'socio.ambos@example.com', 'Sonia', 'Prueba'),
  -- Sin nombre en el perfil: la web y la app lo piden al entrar.
  ('a0000000-0000-4000-8000-000000000007', 'socio.sinnombre@example.com', null, null),
  ('a0000000-0000-4000-8000-000000000008', 'socio.inactivo@example.com', 'Iván', 'Prueba'),
  ('a0000000-0000-4000-8000-000000000009', 'socio.ejemplo@example.com', 'Elsa', 'Prueba')
) as personas (id, correo, nombre, apellidos);

insert into auth.identities (
  provider, provider_id, user_id, identity_data, last_sign_in_at, created_at, updated_at
)
select
  'email', id::text, id, jsonb_build_object('sub', id, 'email', email, 'email_verified', true), now(), now(), now()
from auth.users;

insert into public.gyms (id, name, slug, accepted_currencies) values
  ('b0000000-0000-4000-8000-000000000001', 'Gimnasio Demo', 'demo', '{CUP,USD,EUR}'),
  ('b0000000-0000-4000-8000-000000000002', 'Gimnasio Ejemplo', 'ejemplo', '{CUP}');

-- Puntos aproximados al municipio, primero la longitud. Las direcciones son inventadas.
insert into public.branches
  (id, gym_id, name, address, municipality, province, location, opening_hours, is_public) values
  ('c0000000-0000-4000-8000-000000000001', 'b0000000-0000-4000-8000-000000000001', 'Sede Centro',
   'Calle Ficticia No. 1', 'Centro Habana', 'La Habana', 'POINT(-82.366 23.136)',
   'Mo-Fr 06:00-21:00; Sa 08:00-13:00', true),
  -- Tiene ubicación: solo la oculta is_public.
  ('c0000000-0000-4000-8000-000000000002', 'b0000000-0000-4000-8000-000000000001', 'Sede Playa',
   'Calle Ficticia No. 2', 'Playa', 'La Habana', 'POINT(-82.440 23.100)', null, false),
  ('c0000000-0000-4000-8000-000000000003', 'b0000000-0000-4000-8000-000000000002', 'Sede Matanzas',
   'Calle Ficticia No. 3', 'Matanzas', 'Matanzas', 'POINT(-81.577 23.041)',
   'Mo-Fr 06:00-12:00,15:00-21:00', true);

-- Sin sede significa todas las sedes.
insert into public.gym_staff (id, gym_id, user_id, role, branch_id) values
  ('d0000000-0000-4000-8000-000000000001', 'b0000000-0000-4000-8000-000000000001',
   'a0000000-0000-4000-8000-000000000001', 'owner', null),
  ('d0000000-0000-4000-8000-000000000002', 'b0000000-0000-4000-8000-000000000001',
   'a0000000-0000-4000-8000-000000000002', 'reception', 'c0000000-0000-4000-8000-000000000001'),
  ('d0000000-0000-4000-8000-000000000003', 'b0000000-0000-4000-8000-000000000001',
   'a0000000-0000-4000-8000-000000000003', 'trainer', null),
  ('d0000000-0000-4000-8000-000000000004', 'b0000000-0000-4000-8000-000000000002',
   'a0000000-0000-4000-8000-000000000004', 'owner', null),
  ('d0000000-0000-4000-8000-000000000005', 'b0000000-0000-4000-8000-000000000002',
   'a0000000-0000-4000-8000-000000000004', 'trainer', null);

-- Teléfonos con la longitud de uno cubano que, hasta donde sabemos, no corresponden a ninguno real.
insert into public.members (id, gym_id, user_id, first_name, last_name, phone, email, is_active) values
  -- Gimnasio Demo
  ('e0000000-0000-4000-8000-000000000001', 'b0000000-0000-4000-8000-000000000001',
   'a0000000-0000-4000-8000-000000000005', 'Pablo', 'Prueba', '+53 0000 0001', 'socio.demo@example.com', true),
  ('e0000000-0000-4000-8000-000000000002', 'b0000000-0000-4000-8000-000000000001',
   'a0000000-0000-4000-8000-000000000006', 'Sonia', 'Prueba', '+53 0000 0002', 'socio.ambos@example.com', true),
  ('e0000000-0000-4000-8000-000000000003', 'b0000000-0000-4000-8000-000000000001',
   'a0000000-0000-4000-8000-000000000007', 'Nora', 'Prueba', null, 'socio.sinnombre@example.com', true),
  -- Desactivada: tiene cuenta, pero ya no cuenta como socio.
  ('e0000000-0000-4000-8000-000000000004', 'b0000000-0000-4000-8000-000000000001',
   'a0000000-0000-4000-8000-000000000008', 'Iván', 'Prueba', '+53 0000 0003', null, false),
  ('e0000000-0000-4000-8000-000000000005', 'b0000000-0000-4000-8000-000000000001',
   null, 'Tomás', 'Prueba', '+53 0000 0004', null, true),
  -- Si alguien se registra con este correo, la ficha no debe vincularse sola.
  ('e0000000-0000-4000-8000-000000000006', 'b0000000-0000-4000-8000-000000000001',
   null, 'Celia', 'Prueba', null, 'sincuenta.demo@example.com', true),
  -- Gimnasio Ejemplo
  ('e0000000-0000-4000-8000-000000000007', 'b0000000-0000-4000-8000-000000000002',
   'a0000000-0000-4000-8000-000000000003', 'Ernesto', 'Prueba', null, 'entrenador.demo@example.com', true),
  ('e0000000-0000-4000-8000-000000000008', 'b0000000-0000-4000-8000-000000000002',
   'a0000000-0000-4000-8000-000000000006', 'Sonia', 'Prueba', '+53 0000 0002', 'socio.ambos@example.com', true),
  ('e0000000-0000-4000-8000-000000000009', 'b0000000-0000-4000-8000-000000000002',
   'a0000000-0000-4000-8000-000000000009', 'Elsa', 'Prueba', '+53 0000 0005', 'socio.ejemplo@example.com', true),
  ('e0000000-0000-4000-8000-000000000010', 'b0000000-0000-4000-8000-000000000002',
   null, 'Omar', 'Prueba', '+53 0000 0006', 'sincuenta.ejemplo@example.com', true);

commit;
