-- Sedes publicadas y activas cerca de un punto, de la más cercana a la más lejana.
-- security definer: quien no es del gimnasio no puede leer gyms, y con RLS no se usaría el índice de location.
-- Al saltarse RLS, is_public and is_active es la única barrera.
-- La posición de la persona solo se usa como parámetro: no se guarda. Web y móvil llaman siempre por POST,
-- porque con GET las coordenadas irían en la dirección y quedarían en los registros de los servidores.
create function public.nearby_branches(lat double precision, lng double precision, radius_km double precision)
returns table (
  branch_id uuid,
  gym_id uuid,
  gym_name text,
  branch_name text,
  address text,
  municipality text,
  province text,
  opening_hours text,
  latitude double precision,
  longitude double precision,
  distance_km numeric
)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  punto extensions.geography;
begin
  -- Las comparaciones rechazan también NaN: en Postgres es mayor que cualquier número.
  -- Los mensajes no repiten los valores, para que la posición no acabe en el registro de errores.
  if nearby_branches.lat is null or not (nearby_branches.lat between -90 and 90) then
    raise exception 'La latitud debe estar entre -90 y 90' using errcode = '22023';
  end if;
  if nearby_branches.lng is null or not (nearby_branches.lng between -180 and 180) then
    raise exception 'La longitud debe estar entre -180 y 180' using errcode = '22023';
  end if;
  if nearby_branches.radius_km is null
    or not (nearby_branches.radius_km > 0 and nearby_branches.radius_km <= 100) then
    raise exception 'El radio debe ser mayor que 0 y de 100 km como máximo' using errcode = '22023';
  end if;

  -- PostGIS recibe primero la longitud.
  punto := extensions.st_makepoint(nearby_branches.lng, nearby_branches.lat)::extensions.geography;

  return query
  select b.id, b.gym_id, g.name, b.name, b.address, b.municipality, b.province, b.opening_hours,
    extensions.st_y(b.location::extensions.geometry), extensions.st_x(b.location::extensions.geometry),
    round((d.metros / 1000)::numeric, 2)
  from public.branches as b
  join public.gyms as g on g.id = b.gym_id
  cross join lateral (select extensions.st_distance(b.location, punto) as metros) as d
  where b.is_public and b.is_active
    and extensions.st_dwithin(b.location, punto, nearby_branches.radius_km * 1000)
  -- Por la distancia sin redondear: dos decimales son 10 m.
  order by d.metros, b.id
  limit 100;
end;
$$;
revoke execute on function public.nearby_branches(double precision, double precision, double precision)
  from public, anon;
grant execute on function public.nearby_branches(double precision, double precision, double precision)
  to authenticated;
