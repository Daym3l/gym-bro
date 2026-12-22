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
  -- Destino de la FK compuesta de gym_staff.
  constraint branches_gym_id_id_key unique (gym_id, id),
  constraint branches_name_not_blank check (btrim(name) <> ''),
  constraint branches_public_has_location check (not is_public or location is not null),
  constraint branches_opening_hours_format check (
    opening_hours ~ '^(Mo|Tu|We|Th|Fr|Sa|Su)([-,](Mo|Tu|We|Th|Fr|Sa|Su))* ([01][0-9]|2[0-3]):[0-5][0-9]-(([01][0-9]|2[0-3]):[0-5][0-9]|24:00)(,([01][0-9]|2[0-3]):[0-5][0-9]-(([01][0-9]|2[0-3]):[0-5][0-9]|24:00))*(; (Mo|Tu|We|Th|Fr|Sa|Su)([-,](Mo|Tu|We|Th|Fr|Sa|Su))* ([01][0-9]|2[0-3]):[0-5][0-9]-(([01][0-9]|2[0-3]):[0-5][0-9]|24:00)(,([01][0-9]|2[0-3]):[0-5][0-9]-(([01][0-9]|2[0-3]):[0-5][0-9]|24:00))*)*$'
  )
);
alter table public.branches enable row level security;

create index branches_location_idx on public.branches using gist (location);

-- Un rol por fila: quien es dueño y entrenador tiene dos filas. branch_id nulo significa todas las sedes.
create table public.gym_staff (
  id uuid primary key default gen_random_uuid(),
  gym_id uuid not null,
  user_id uuid not null,
  role public.gym_role not null,
  branch_id uuid,
  created_at timestamptz not null default now(),
  constraint gym_staff_gym_id_fkey foreign key (gym_id) references public.gyms (id),
  constraint gym_staff_user_id_fkey foreign key (user_id) references public.profiles (id),
  -- Compuesta para que la sede sea siempre del mismo gimnasio.
  constraint gym_staff_branch_fkey foreign key (gym_id, branch_id) references public.branches (gym_id, id),
  constraint gym_staff_gym_id_user_id_role_key unique (gym_id, user_id, role)
);
alter table public.gym_staff enable row level security;

create index gym_staff_user_id_idx on public.gym_staff (user_id);

create table public.members (
  id uuid primary key default gen_random_uuid(),
  gym_id uuid not null,
  user_id uuid,
  first_name text not null,
  last_name text not null,
  phone text,
  email text,
  created_at timestamptz not null default now(),
  constraint members_gym_id_fkey foreign key (gym_id) references public.gyms (id),
  constraint members_user_id_fkey foreign key (user_id) references public.profiles (id) on delete set null,
  constraint members_gym_id_user_id_key unique (gym_id, user_id),
  constraint members_names_not_blank check (btrim(first_name) <> '' and btrim(last_name) <> ''),
  constraint members_contact_required check (
    coalesce(nullif(btrim(phone), ''), nullif(btrim(email), '')) is not null
  )
);
alter table public.members enable row level security;

create index members_user_id_idx on public.members (user_id);

-- Teléfono y email únicos por gimnasio, sin contar separadores, espacios ni mayúsculas.
create unique index members_gym_id_phone_key on public.members
  (gym_id, (nullif(regexp_replace(phone, '[^0-9]', '', 'g'), '')));
create unique index members_gym_id_email_key on public.members
  (gym_id, (nullif(lower(btrim(email)), '')));
