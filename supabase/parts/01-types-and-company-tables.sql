-- PART 1/8: 01-types-and-company-tables.sql
-- Execute all parts in numerical order, each once, in the same Supabase SQL Editor project.

-- Omnisuite / Supabase PostgreSQL schema
-- Run once in Supabase SQL Editor on a new project.
-- Client access is controlled by RLS; never put the service-role key in the browser.

create extension if not exists pgcrypto;

create type public.company_role as enum (
  'admin_societe', 'chef_agence', 'chauffeur_convoyeur', 'dispatcheur'
);
create type public.employee_status as enum (
  'en_service', 'pause', 'fin_de_service', 'hors_service'
);
create type public.trip_status as enum (
  'planned', 'boarding', 'in_progress', 'completed', 'cancelled'
);
create type public.booking_status as enum (
  'pending_payment', 'confirmed', 'cancelled', 'used', 'refunded'
);
create type public.payment_status as enum (
  'pending', 'succeeded', 'failed', 'refunded'
);
create type public.alert_severity as enum ('info', 'warning', 'critical');
create type public.report_category as enum (
  'route_piste', 'panne', 'retard_controle', 'colis', 'autre'
);
create type public.package_status as enum (
  'received', 'in_transit', 'ready_for_pickup', 'delivered', 'cancelled'
);
create type public.mission_status as enum (
  'draft', 'assigned', 'in_progress', 'completed', 'cancelled'
);

create sequence public.company_code_seq start 1044;

create table public.companies (
  id uuid primary key default gen_random_uuid(),
  company_code text not null unique,
  slug text not null unique check (slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),
  name text not null,
  ceo_name text,
  support_phone text,
  country text not null default 'Mali',
  currency text not null default 'XOF' check (currency in ('XOF', 'USD', 'GNF')),
  logo_path text check (logo_path is null or split_part(logo_path, '/', 1) = id::text),
  is_active boolean not null default true,
  trial_started_at timestamptz not null default now(),
  trial_ends_at timestamptz not null default (now() + interval '7 days'),
  subscription_status text not null default 'trial'
    check (subscription_status in ('trial', 'active', 'past_due', 'expired', 'cancelled')),
  created_by uuid not null references auth.users(id) on delete restrict,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.profiles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null default '',
  phone text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.company_members (
  company_id uuid not null references public.companies(id) on delete cascade,
  user_id uuid not null references public.profiles(user_id) on delete cascade,
  role public.company_role not null,
  agency_id uuid,
  presence public.employee_status not null default 'hors_service',
  presence_changed_at timestamptz not null default now(),
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (company_id, user_id)
);

create table public.agencies (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  name text not null,
  city text not null,
  address text,
  latitude double precision check (latitude between -90 and 90),
  longitude double precision check (longitude between -180 and 180),
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (company_id, id),
  unique (company_id, name)
);

alter table public.company_members
  add constraint company_members_agency_fk
  foreign key (company_id, agency_id)
  references public.agencies(company_id, id)
  on delete set null (agency_id);

create table public.company_invites (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  token_hash text not null unique,
  invited_email text,
  role public.company_role not null
    check (role in ('chef_agence', 'chauffeur_convoyeur', 'dispatcheur')),
  expires_at timestamptz not null,
  used_by uuid references auth.users(id) on delete set null,
  used_at timestamptz,
  created_by uuid not null references auth.users(id) on delete restrict,
  created_at timestamptz not null default now()
);

create table public.vehicles (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  agency_id uuid,
  registration text not null,
  display_name text not null,
  make_model text,
  seat_count integer not null check (seat_count between 1 and 200),
  status text not null default 'available'
    check (status in ('available', 'in_service', 'maintenance', 'inactive')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (company_id, id),
  unique (company_id, registration),
  foreign key (company_id, agency_id)
    references public.agencies(company_id, id) on delete set null (agency_id)
);

create table public.routes (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  origin_city text not null,
  destination_city text not null,
  corridor text,
  distance_km numeric(8,2) check (distance_km is null or distance_km > 0),
  fare_xof integer not null check (fare_xof >= 0),
  fare_usd numeric(10,2) check (fare_usd is null or fare_usd >= 0),
  origin_station text,
  destination_station text,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (company_id, id)
);

create table public.trips (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  route_id uuid not null,
  vehicle_id uuid,
  driver_user_id uuid,
  departure_at timestamptz not null,
  arrival_at timestamptz,
  departure_station text not null,
  status public.trip_status not null default 'planned',
  fare_xof integer not null check (fare_xof >= 0),
  seat_count integer not null check (seat_count between 1 and 200),
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (company_id, id),
  foreign key (company_id, route_id)
    references public.routes(company_id, id) on delete restrict,
  foreign key (company_id, vehicle_id)
    references public.vehicles(company_id, id) on delete set null (vehicle_id),
  foreign key (company_id, driver_user_id)
    references public.company_members(company_id, user_id) on delete set null (driver_user_id)
);
create index trips_search_idx on public.trips (departure_at, company_id, status);
