create type public.gym_role as enum ('owner', 'reception', 'trainer');
create type public.currency as enum ('CUP', 'USD', 'EUR');

create table public.gyms (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  slug text not null,
  timezone text not null default 'America/Havana',
  accepted_currencies public.currency[] not null,
  created_at timestamptz not null default now(),
  constraint gyms_slug_key unique (slug),
  constraint gyms_name_not_blank check (btrim(name) <> ''),
  constraint gyms_slug_format check (slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),
  -- Una zona desconocida lanza 22023 al evaluar la conversión.
  constraint gyms_timezone_valid check (
    btrim(timezone) <> ''
    and (timestamp '2000-01-01 00:00' at time zone timezone) is not null
  ),
  -- Rechaza vacío, repetidos y elementos nulos.
  constraint gyms_currencies_valid check (
    cardinality(accepted_currencies) > 0
    and cardinality(accepted_currencies) =
        (accepted_currencies @> '{CUP}'::public.currency[])::int
      + (accepted_currencies @> '{USD}'::public.currency[])::int
      + (accepted_currencies @> '{EUR}'::public.currency[])::int
  )
);
alter table public.gyms enable row level security;

create table public.profiles (
  id uuid primary key,
  first_name text,
  last_name text,
  height_m numeric(3, 2),
  created_at timestamptz not null default now(),
  constraint profiles_id_fkey foreign key (id) references auth.users (id) on delete cascade,
  constraint profiles_height_m_range check (height_m between 0.50 and 3.00)
);
alter table public.profiles enable row level security;

create table public.branches (
  id uuid primary key default gen_random_uuid(),
  gym_id uuid not null,
  name text not null,
  address text,
  municipality text,
  province text,
  location extensions.geography(Point, 4326),
  -- Subconjunto de la notación opening_hours de OpenStreetMap, en hora local del gimnasio.
  opening_hours text,
  is_public boolean not null default false,
  created_at timestamptz not null default now(),
  constraint branches_gym_id_fkey foreign key (gym_id) references public.gyms (id),
  constraint branches_name_not_blank check (btrim(name) <> ''),
  constraint branches_public_has_location check (not is_public or location is not null),
  constraint branches_opening_hours_format check (
    opening_hours ~ '^(Mo|Tu|We|Th|Fr|Sa|Su)([-,](Mo|Tu|We|Th|Fr|Sa|Su))* ([01][0-9]|2[0-3]):[0-5][0-9]-(([01][0-9]|2[0-3]):[0-5][0-9]|24:00)(,([01][0-9]|2[0-3]):[0-5][0-9]-(([01][0-9]|2[0-3]):[0-5][0-9]|24:00))*(; (Mo|Tu|We|Th|Fr|Sa|Su)([-,](Mo|Tu|We|Th|Fr|Sa|Su))* ([01][0-9]|2[0-3]):[0-5][0-9]-(([01][0-9]|2[0-3]):[0-5][0-9]|24:00)(,([01][0-9]|2[0-3]):[0-5][0-9]-(([01][0-9]|2[0-3]):[0-5][0-9]|24:00))*)*$'
  )
);
alter table public.branches enable row level security;

create index branches_location_idx on public.branches using gist (location);
