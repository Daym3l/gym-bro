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
