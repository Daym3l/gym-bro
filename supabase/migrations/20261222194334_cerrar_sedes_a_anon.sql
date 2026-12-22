-- Hace falta una cuenta para entrar a la app: nadie sin sesión lee sedes.
-- Sobre la tabla, revoke all retira también los permisos por columna.
revoke all on public.branches from anon;
alter policy branches_select_public on public.branches to authenticated;
