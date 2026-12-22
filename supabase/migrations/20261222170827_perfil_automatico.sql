-- Toda cuenta nueva tiene su perfil. Si no se puede crear, el registro falla: no se capturan errores.
-- raw_user_meta_data lo escribe el propio usuario: solo sirve como nombre visible, nunca para permisos.
create function public.handle_new_user()
returns trigger
language plpgsql
volatile
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, first_name, last_name)
  select
    new.id,
    coalesce(nombres.given_name, nombres.full_name, nombres.name),
    -- El nombre completo no se parte: sin given_name, los apellidos quedan nulos.
    case when nombres.given_name is not null then nombres.family_name end
  from (
    select
      max(valor) filter (where clave = 'given_name') as given_name,
      max(valor) filter (where clave = 'family_name') as family_name,
      max(valor) filter (where clave = 'full_name') as full_name,
      max(valor) filter (where clave = 'name') as name
    from (
      select
        clave,
        -- El btrim exterior quita el espacio que puede dejar el recorte.
        nullif(btrim(left(btrim(
          regexp_replace(new.raw_user_meta_data ->> clave, '\s+', ' ', 'g')
        ), 100)), '') as valor
      from unnest(array['given_name', 'family_name', 'full_name', 'name']) as claves (clave)
      where jsonb_typeof(new.raw_user_meta_data -> clave) = 'string'
    ) as valores
  ) as nombres;
  return new;
end;
$$;
revoke execute on function public.handle_new_user() from public, anon, authenticated;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();
