begin;
select plan(3);

select has_extension('extensions', 'postgis', 'PostGIS está instalado en el esquema extensions');
select isnt(extensions.postgis_version(), null, 'postgis_version() devuelve una versión');
select isnt(
  extensions.st_distance(
    extensions.st_makepoint(-82.38, 23.13)::extensions.geography,
    extensions.st_makepoint(-82.35, 23.11)::extensions.geography
  ),
  null,
  'se puede calcular una distancia entre dos puntos'
);

select * from finish();
rollback;
