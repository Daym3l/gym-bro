begin;
select plan(1);

insert into public.gyms (id, name, slug, accepted_currencies) values
  ('00000000-0000-4000-8000-00000000000a', 'Gimnasio A', 'gimnasio-a', '{CUP}');

-- AC-12: 101 sedes, cada una más al norte que la anterior y dadas de alta de la más lejana a la más cercana.
insert into public.branches (gym_id, name, location, is_public)
select '00000000-0000-4000-8000-00000000000a', 'Sede ' || n, extensions.st_makepoint(0, n * 0.001), true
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
