-- PART 2/8: 02-bookings-and-operations-tables.sql
-- Execute all parts in numerical order, each once, in the same Supabase SQL Editor project.

create table public.bookings (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  trip_id uuid not null,
  passenger_user_id uuid references auth.users(id) on delete set null,
  passenger_name text not null,
  passenger_phone text not null,
  seat_number text not null,
  fare_xof integer not null check (fare_xof >= 0),
  status public.booking_status not null default 'pending_payment',
  ticket_code text not null unique default upper(encode(gen_random_bytes(8), 'hex')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (company_id, id),
  foreign key (company_id, trip_id)
    references public.trips(company_id, id) on delete restrict
);
create unique index bookings_reserved_seat_idx
  on public.bookings (trip_id, seat_number)
  where status in ('pending_payment', 'confirmed', 'used');
create index bookings_company_created_idx on public.bookings (company_id, created_at desc);

create table public.payments (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  booking_id uuid,
  purpose text not null check (purpose in ('ticket', 'subscription', 'return_marketplace')),
  provider text not null,
  provider_reference text,
  amount_minor bigint not null check (amount_minor >= 0),
  currency text not null check (currency in ('XOF', 'USD', 'GNF')),
  status public.payment_status not null default 'pending',
  commission_minor bigint not null default 0 check (commission_minor >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (company_id, id),
  foreign key (company_id, booking_id)
    references public.bookings(company_id, id) on delete set null (booking_id)
);

create table public.payment_settings (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  country text not null,
  method text not null check (method in (
    'orange_money', 'moov_money', 'wave', 'mtn_momo',
    'visa_mastercard', 'cash', 'fedapay', 'paydunya'
  )),
  is_enabled boolean not null default false,
  merchant_identifier text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (company_id, country, method)
);

create table public.subscriptions (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  plan_code text not null check (plan_code in ('per_bus', 'medium_fleet', 'large_fleet', 'unlimited')),
  bus_count integer not null default 0 check (bus_count >= 0),
  amount_minor bigint not null check (amount_minor >= 0),
  currency text not null check (currency in ('XOF', 'USD')),
  status text not null default 'pending'
    check (status in ('trial', 'pending', 'active', 'past_due', 'expired', 'cancelled')),
  period_starts_at timestamptz,
  period_ends_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (company_id, id)
);

create table public.cash_entries (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  agency_id uuid not null,
  created_by uuid not null references auth.users(id) on delete restrict,
  kind text not null check (kind in ('ticket_sale', 'package', 'expense', 'adjustment')),
  amount_xof bigint not null,
  note text,
  created_at timestamptz not null default now(),
  foreign key (company_id, agency_id)
    references public.agencies(company_id, id) on delete restrict
);

create table public.employee_presence_events (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null,
  user_id uuid not null,
  status public.employee_status not null,
  changed_at timestamptz not null default now(),
  foreign key (company_id, user_id)
    references public.company_members(company_id, user_id) on delete cascade
);

create table public.gps_positions (
  id bigint generated always as identity primary key,
  company_id uuid not null,
  user_id uuid not null,
  vehicle_id uuid,
  latitude double precision not null check (latitude between -90 and 90),
  longitude double precision not null check (longitude between -180 and 180),
  accuracy_m numeric(8,2),
  recorded_at timestamptz not null default now(),
  foreign key (company_id, user_id)
    references public.company_members(company_id, user_id) on delete cascade,
  foreign key (company_id, vehicle_id)
    references public.vehicles(company_id, id) on delete set null (vehicle_id)
);
create index gps_positions_company_time_idx
  on public.gps_positions (company_id, recorded_at desc);

create table public.alerts (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  created_by uuid references auth.users(id) on delete set null,
  category text not null,
  severity public.alert_severity not null default 'info',
  message text not null,
  latitude double precision check (latitude is null or latitude between -90 and 90),
  longitude double precision check (longitude is null or longitude between -180 and 180),
  acknowledged_at timestamptz,
  created_at timestamptz not null default now()
);

create table public.packages (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  origin_agency_id uuid,
  destination_agency_id uuid,
  tracking_code text not null,
  pickup_code_hash text,
  photo_path text,
  status public.package_status not null default 'received',
  sender_name text,
  sender_phone text,
  recipient_name text,
  recipient_phone text,
  received_by uuid references auth.users(id) on delete set null,
  delivered_at timestamptz,
  delivery_photo_path text,
  delivery_signature_path text,
  delivery_latitude double precision check (delivery_latitude is null or delivery_latitude between -90 and 90),
  delivery_longitude double precision check (delivery_longitude is null or delivery_longitude between -180 and 180),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (company_id, tracking_code),
  foreign key (company_id, origin_agency_id)
    references public.agencies(company_id, id) on delete set null (origin_agency_id),
  foreign key (company_id, destination_agency_id)
    references public.agencies(company_id, id) on delete set null (destination_agency_id)
);
