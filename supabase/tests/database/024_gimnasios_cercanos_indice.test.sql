begin;
truncate auth.users, public.gyms cascade; -- Parte sin el seed; el rollback final lo restaura.
select plan(5);

insert into public.gyms (id, name, slug, accepted_currencies) values
  ('00000000-0000-4000-8000-00000000000a', 'Gimnasio A', 'gimnasio-a', '{CUP}');

-- AC-13: 1 000 sedes en rejilla por Cuba y diez búsquedas distintas, cada una con pocas dentro del radio.
-- Con pocas filas o un radio muy amplio, no usar el índice sería lo correcto.
insert into public.branches (gym_id, name, location, is_public)
select '00000000-0000-4000-8000-00000000000a', format('Cuba %s-%s', x, y),
  extensions.st_makepoint(-84.5 + x * 0.25, 20 + y * 0.13), true
from generate_series(0, 39) as x, generate_series(0, 24) as y;
analyze public.branches;
create temp table busquedas as
select n, 22 + n * 0.07 as lat, -80 + n * 0.11 as lng from generate_series(0, 9) as n;

-- Postgres cuenta los recorridos de la transacción en curso: por índice, en el índice; secuenciales, en la tabla.
create temp table recorridos (momento text, indice bigint, secuencial bigint);
insert into recorridos values ('antes',
  pg_stat_get_xact_numscans(to_regclass('public.branches_location_idx')),
  pg_stat_get_xact_numscans('public.branches'::regclass));
create temp table encontradas as
select b.n, r.branch_id
from busquedas as b
cross join lateral public.nearby_branches(lat => b.lat, lng => b.lng, radius_km => 30) as r;
insert into recorridos values ('después',
  pg_stat_get_xact_numscans(to_regclass('public.branches_location_idx')),
  pg_stat_get_xact_numscans('public.branches'::regclass));

select cmp_ok(
  (select max(indice) - min(indice) from recorridos), '>=', 10::bigint,
  'diez búsquedas recorren al menos diez veces el índice de location'
);
select is(
  (select max(secuencial) - min(secuencial) from recorridos), 0::bigint,
  'ninguna búsqueda recorre branches entera'
);
select set_eq(
  'select n, branch_id from encontradas',
  $$ select b.n, s.id
     from busquedas as b
     join public.branches as s on extensions.st_distance(
       s.location, extensions.st_makepoint(b.lng, b.lat)::extensions.geography
     ) <= 30000 $$,
  'cada búsqueda trae las mismas sedes que la comparación directa de distancias'
);
select is(
  (select count(distinct n) from encontradas), 10::bigint,
  'las diez búsquedas encuentran alguna sede'
);

-- AC-12: lejos de las anteriores, 101 sedes, cada una más al norte que la anterior.
-- Se dan de alta de la más lejana a la más cercana.
insert into public.branches (gym_id, name, location, is_public)
select '00000000-0000-4000-8000-00000000000a', 'Sede ' || n,
  extensions.st_makepoint(0, n * 0.001), true
from generate_series(101, 1, -1) as n;
select is(
  array(
    select r.branch_name
    from public.nearby_branches(lat => 0, lng => 0, radius_km => 100) with ordinality as r
    order by r.ordinality
  ),
  array(select 'Sede ' || n from generate_series(1, 100) as n order by n),
  'con 101 sedes dentro del radio devuelve las 100 más cercanas'
);

select * from finish();
rollback;
