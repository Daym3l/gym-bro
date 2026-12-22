-- Socios y sedes no se borran: se desactivan. Las filas existentes quedan activas.
alter table public.members add column is_active boolean not null default true;
-- Desactivar una sede no cambia is_public: al reactivarla vuelve como estaba.
alter table public.branches add column is_active boolean not null default true;

-- Una ficha desactivada no cuenta como socio. create or replace conserva los permisos, pero no los demás
-- atributos: por eso se repiten.
create or replace function public.is_gym_member(gym_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.members as m
    where m.gym_id = is_gym_member.gym_id
      and m.user_id = auth.uid()
      and m.is_active
  );
$$;

-- Un gimnasio nunca se queda sin dueño. Para cambiar al único, primero se añade al nuevo.
-- security definer: un dueño que se quita a sí mismo ya no vería las demás filas por RLS.
create function public.enforce_last_owner()
returns trigger
language plpgsql
volatile
security definer
set search_path = ''
as $$
begin
  -- Serializa las bajas de dueños del mismo gimnasio.
  perform 1 from public.gyms as g where g.id = old.gym_id for no key update;
  if not exists (
    select 1 from public.gym_staff as s
    where s.gym_id = old.gym_id and s.role = 'owner'
  ) then
    raise exception 'El gimnasio debe conservar al menos un dueño' using errcode = '23514';
  end if;
  return null;
end;
$$;
revoke execute on function public.enforce_last_owner() from public, anon, authenticated;

-- after, no before: así cada fila ve el resultado completo de la sentencia.
create trigger gym_staff_last_owner_delete
  after delete on public.gym_staff
  for each row
  when (old.role = 'owner')
  execute function public.enforce_last_owner();
create trigger gym_staff_last_owner_update
  after update on public.gym_staff
  for each row
  when (old.role = 'owner' and (new.role <> old.role or new.gym_id <> old.gym_id))
  execute function public.enforce_last_owner();
