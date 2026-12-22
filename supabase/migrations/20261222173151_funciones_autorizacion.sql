-- Responden sobre la persona de la sesión (auth.uid()), siempre true o false: sin sesión, false.
-- security definer: leen las tablas sin RLS, así una política de esas mismas tablas puede usarlas sin recursión.
-- Los parámetros van calificados con el nombre de la función: sin calificar, mandaría la columna del
-- mismo nombre y la condición sería cierta en las filas de cualquier gimnasio.

-- roles nulo o vacío significa ninguno. No distingue sedes: basta con el rol en el gimnasio.
create function public.is_gym_staff(gym_id uuid, roles public.gym_role[])
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.gym_staff as s
    where s.gym_id = is_gym_staff.gym_id
      and s.user_id = auth.uid()
      and s.role = any (is_gym_staff.roles)
  );
$$;
-- anon también la ejecuta: las políticas se evalúan con los permisos de quien consulta.
revoke execute on function public.is_gym_staff(uuid, public.gym_role[]) from public;
grant execute on function public.is_gym_staff(uuid, public.gym_role[]) to anon, authenticated, service_role;
