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
