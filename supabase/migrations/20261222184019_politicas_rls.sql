-- Dos barreras: RLS decide qué filas; los permisos por columna, qué columnas y operaciones.
-- Se retira todo y después se concede solo lo necesario, siempre con lista de columnas:
-- así una columna futura nace cerrada.
revoke all on public.profiles, public.gyms, public.branches, public.gym_staff, public.members
  from public, anon, authenticated;

-- Perfil: cada persona, solo el suyo. Se crea y se borra con la cuenta.
grant select (id, first_name, last_name, height_m, created_at) on public.profiles to authenticated;
grant update (first_name, last_name, height_m) on public.profiles to authenticated;
create policy profiles_select on public.profiles for select to authenticated
  using (id = (select auth.uid()));
create policy profiles_update on public.profiles for update to authenticated
  using (id = (select auth.uid()))
  with check (id = (select auth.uid()));

-- Gimnasio: lo ven su personal y sus socios; lo edita el dueño, menos la dirección web.
grant select (id, name, slug, timezone, accepted_currencies, created_at) on public.gyms to authenticated;
grant update (name, timezone, accepted_currencies) on public.gyms to authenticated;
create policy gyms_select on public.gyms for select to authenticated
  using (
    public.is_gym_staff(id, '{owner,reception,trainer}')
    or public.is_gym_member(id)
  );
create policy gyms_update on public.gyms for update to authenticated
  using (public.is_gym_staff(id, '{owner}'))
  with check (public.is_gym_staff(id, '{owner}'));

-- Sedes: las publicadas y activas las ve cualquiera, también sin cuenta. No se borran: se desactivan.
grant select (id, gym_id, name, address, municipality, province, location, opening_hours)
  on public.branches to anon;
grant select (
  id, gym_id, name, address, municipality, province, location, opening_hours, is_public, is_active, created_at
) on public.branches to authenticated;
grant insert (gym_id, name, address, municipality, province, location, opening_hours, is_public)
  on public.branches to authenticated;
grant update (name, address, municipality, province, location, opening_hours, is_public, is_active)
  on public.branches to authenticated;
create policy branches_select_public on public.branches for select to anon, authenticated
  using (is_public and is_active);
create policy branches_select_gym on public.branches for select to authenticated
  using (
    public.is_gym_staff(gym_id, '{owner,reception,trainer}')
    or (is_active and public.is_gym_member(gym_id))
  );
create policy branches_insert on public.branches for insert to authenticated
  with check (public.is_gym_staff(gym_id, '{owner}'));
create policy branches_update on public.branches for update to authenticated
  using (public.is_gym_staff(gym_id, '{owner}'))
  with check (public.is_gym_staff(gym_id, '{owner}'));

-- Personal: cada uno ve su propio rol; la lista completa y los cambios, solo el dueño.
grant select (id, gym_id, user_id, role, branch_id, created_at) on public.gym_staff to authenticated;
grant insert (gym_id, user_id, role, branch_id) on public.gym_staff to authenticated;
grant update (role, branch_id) on public.gym_staff to authenticated;
grant delete on public.gym_staff to authenticated;
create policy gym_staff_select on public.gym_staff for select to authenticated
  using (user_id = (select auth.uid()) or public.is_gym_staff(gym_id, '{owner}'));
create policy gym_staff_insert on public.gym_staff for insert to authenticated
  with check (public.is_gym_staff(gym_id, '{owner}'));
create policy gym_staff_update on public.gym_staff for update to authenticated
  using (public.is_gym_staff(gym_id, '{owner}'))
  with check (public.is_gym_staff(gym_id, '{owner}'));
create policy gym_staff_delete on public.gym_staff for delete to authenticated
  using (public.is_gym_staff(gym_id, '{owner}'));

-- El dueño ve los nombres de su personal sin abrir profiles, que incluye la estatura.
-- Sin permiso, cero filas. Los nombres pueden ser nulos.
create function public.gym_staff_names(gym_id uuid)
returns table (
  staff_id uuid,
  user_id uuid,
  role public.gym_role,
  branch_id uuid,
  first_name text,
  last_name text
)
language sql
stable
security definer
set search_path = ''
as $$
  select s.id, s.user_id, s.role, s.branch_id, p.first_name, p.last_name
  from public.gym_staff as s
  join public.profiles as p on p.id = s.user_id
  where s.gym_id = gym_staff_names.gym_id
    and public.is_gym_staff(gym_staff_names.gym_id, '{owner}');
$$;
revoke execute on function public.gym_staff_names(uuid) from public, anon;
grant execute on function public.gym_staff_names(uuid) to authenticated;

-- Socios: los gestionan dueño y recepción; cada socio ve su ficha, también desactivada.
-- user_id no se puede fijar: una ficha solo se vincula por código de invitación o solicitud aceptada.
grant select (id, gym_id, user_id, first_name, last_name, phone, email, is_active, created_at)
  on public.members to authenticated;
grant insert (gym_id, first_name, last_name, phone, email) on public.members to authenticated;
grant update (first_name, last_name, phone, email, is_active) on public.members to authenticated;
create policy members_select on public.members for select to authenticated
  using (user_id = (select auth.uid()) or public.is_gym_staff(gym_id, '{owner,reception}'));
create policy members_insert on public.members for insert to authenticated
  with check (public.is_gym_staff(gym_id, '{owner,reception}'));
create policy members_update on public.members for update to authenticated
  using (public.is_gym_staff(gym_id, '{owner,reception}'))
  with check (public.is_gym_staff(gym_id, '{owner,reception}'));

-- El entrenador ve solo los nombres de los socios activos. No basta una política: usa el mismo rol
-- de Postgres que dueño y recepción, así que quien pudiera leer la fila podría pedir también el teléfono.
create function public.gym_member_names(gym_id uuid)
returns table (id uuid, first_name text, last_name text)
language sql
stable
security definer
set search_path = ''
as $$
  select m.id, m.first_name, m.last_name
  from public.members as m
  where m.gym_id = gym_member_names.gym_id
    and m.is_active
    and public.is_gym_staff(gym_member_names.gym_id, '{owner,reception,trainer}');
$$;
revoke execute on function public.gym_member_names(uuid) from public, anon;
grant execute on function public.gym_member_names(uuid) to authenticated;
