-- Dos barreras: RLS decide qué filas; los permisos por columna, qué columnas y operaciones.
-- Se retira todo y después se concede solo lo necesario, siempre con lista de columnas:
-- así una columna futura nace cerrada.
revoke all on public.profiles, public.gyms, public.branches, public.gym_staff, public.members
  from public, anon, authenticated;
