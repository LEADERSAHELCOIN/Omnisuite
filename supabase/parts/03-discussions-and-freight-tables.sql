-- PART 3/8: 03-discussions-and-freight-tables.sql
-- Execute all parts in numerical order, each once, in the same Supabase SQL Editor project.

create table public.discussion_messages (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  author_user_id uuid not null references auth.users(id) on delete restrict,
  body text not null check (length(body) between 1 and 5000),
  is_pinned boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index discussion_messages_company_time_idx
  on public.discussion_messages (company_id, created_at desc);

create table public.discussion_reports (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  author_user_id uuid not null references auth.users(id) on delete restrict,
  category public.report_category not null,
  details text not null check (length(details) between 1 and 5000),
  photo_path text,
  latitude double precision check (latitude is null or latitude between -90 and 90),
  longitude double precision check (longitude is null or longitude between -180 and 180),
  severity public.alert_severity not null default 'info',
  created_at timestamptz not null default now()
);

create table public.meetings (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  created_by uuid not null references auth.users(id) on delete restrict,
  subject text not null,
  starts_at timestamptz not null,
  minutes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (company_id, id)
);
create table public.meeting_participants (
  meeting_id uuid not null,
  company_id uuid not null references public.companies(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  attending boolean not null default true,
  responded_at timestamptz not null default now(),
  primary key (meeting_id, user_id),
  foreign key (company_id, meeting_id)
    references public.meetings(company_id, id) on delete cascade,
  foreign key (company_id, user_id)
    references public.company_members(company_id, user_id) on delete cascade
);

create table public.fuel_expenses (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  vehicle_id uuid,
  driver_user_id uuid not null references auth.users(id) on delete restrict,
  litres numeric(10,2) not null check (litres > 0),
  amount_xof bigint not null check (amount_xof >= 0),
  odometer_km numeric(10,2),
  receipt_path text,
  purchased_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  foreign key (company_id, vehicle_id)
    references public.vehicles(company_id, id) on delete set null (vehicle_id),
  foreign key (company_id, driver_user_id)
    references public.company_members(company_id, user_id) on delete restrict
);

create table public.freight_missions (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  route_id uuid,
  vehicle_id uuid,
  driver_user_id uuid,
  title text not null,
  cargo_description text,
  status public.mission_status not null default 'draft',
  planned_at timestamptz,
  delivery_photo_path text,
  delivery_signature_path text,
  delivery_latitude double precision check (delivery_latitude is null or delivery_latitude between -90 and 90),
  delivery_longitude double precision check (delivery_longitude is null or delivery_longitude between -180 and 180),
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  foreign key (company_id, route_id)
    references public.routes(company_id, id) on delete set null (route_id),
  foreign key (company_id, vehicle_id)
    references public.vehicles(company_id, id) on delete set null (vehicle_id),
  foreign key (company_id, driver_user_id)
    references public.company_members(company_id, user_id) on delete set null (driver_user_id)
);

-- Cross-company market listings reveal the corridor only. Private rates remain
-- visible to members of the listing company and are not exposed by the view.
create table public.return_freight_offers (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  origin_city text not null,
  destination_city text not null,
  available_at timestamptz not null,
  cargo_description text,
  status text not null default 'open' check (status in ('open', 'assigned', 'closed')),
  created_by uuid not null references auth.users(id) on delete restrict,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (company_id, id)
);
create table public.return_freight_rates (
  offer_id uuid not null,
  company_id uuid not null references public.companies(id) on delete cascade,
  private_rate_xof bigint not null check (private_rate_xof >= 0),
  updated_at timestamptz not null default now(),
  primary key (offer_id),
  foreign key (company_id, offer_id)
    references public.return_freight_offers(company_id, id) on delete cascade
);
create view public.return_freight_marketplace
  with (security_invoker = true)
as
  select id, company_id, origin_city, destination_city, available_at,
         cargo_description, status, created_at
  from public.return_freight_offers
  where status = 'open';
