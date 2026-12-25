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

-- Shared helpers use the table owner's privileges to avoid recursive RLS checks.
create function public.is_company_member(p_company_id uuid)
returns boolean
language sql stable security definer
set search_path = public, pg_temp
as $$
  select exists (
    select 1 from public.company_members m
    where m.company_id = p_company_id
      and m.user_id = (select auth.uid())
      and m.is_active
  );
$$;

create function public.has_company_role(p_company_id uuid, p_roles public.company_role[])
returns boolean
language sql stable security definer
set search_path = public, pg_temp
as $$
  select exists (
    select 1 from public.company_members m
    where m.company_id = p_company_id
      and m.user_id = (select auth.uid())
      and m.is_active
      and m.role = any(p_roles)
  );
$$;

create function public.can_view_profile(p_user_id uuid)
returns boolean
language sql stable security definer
set search_path = public, pg_temp
as $$
  select p_user_id = (select auth.uid()) or exists (
    select 1
    from public.company_members mine
    join public.company_members theirs on theirs.company_id = mine.company_id
    where mine.user_id = (select auth.uid()) and mine.is_active
      and theirs.user_id = p_user_id and theirs.is_active
  );
$$;

-- Safe public fields only; subscription and owner data use a separate admin view.
create view public.portal_companies
  with (security_invoker = false)
as
  select id, slug, name, support_phone, country, currency, logo_path
  from public.companies
  where is_active;

create view public.portal_payment_methods
  with (security_invoker = false)
as
  select p.company_id, p.country, p.method
  from public.payment_settings p
  join public.companies c on c.id = p.company_id
  where p.is_enabled and c.is_active;

create view public.company_admin_details
  with (security_invoker = false)
as
  select c.id, c.company_code, c.slug, c.name, c.ceo_name, c.support_phone,
         c.country, c.currency, c.logo_path, c.trial_started_at, c.trial_ends_at,
         c.subscription_status, c.created_at
  from public.companies c
  where public.has_company_role(c.id, array['admin_societe']::public.company_role[]);

create function public.touch_updated_at()
returns trigger language plpgsql
set search_path = public, pg_temp
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

create function public.create_company_with_owner(
  p_name text,
  p_slug text,
  p_support_phone text,
  p_country text default 'Mali',
  p_ceo_name text default null
)
returns uuid
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_company_id uuid;
  v_user_id uuid := auth.uid();
begin
  if v_user_id is null then
    raise exception 'Une session authentifiée est nécessaire.';
  end if;
  if length(trim(coalesce(p_name, ''))) < 2
     or p_slug !~ '^[a-z0-9]+(-[a-z0-9]+)*$' then
    raise exception 'Nom ou slug de compagnie invalide.';
  end if;
  if not exists (select 1 from public.profiles p where p.user_id = v_user_id) then
    insert into public.profiles (user_id, full_name)
    values (v_user_id, coalesce(p_ceo_name, ''));
  end if;
  insert into public.companies (
    company_code, slug, name, ceo_name, support_phone, country, created_by
  )
  values (
    'OMN-' || lpad(nextval('public.company_code_seq')::text, 4, '0'),
    lower(trim(p_slug)), trim(p_name), nullif(trim(p_ceo_name), ''),
    nullif(trim(p_support_phone), ''), trim(p_country), v_user_id
  )
  returning id into v_company_id;
  insert into public.company_members (company_id, user_id, role)
  values (v_company_id, v_user_id, 'admin_societe');
  return v_company_id;
end;
$$;

create function public.set_my_presence(
  p_company_id uuid,
  p_presence public.employee_status
)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  update public.company_members
  set presence = p_presence, presence_changed_at = now()
  where company_id = p_company_id and user_id = auth.uid() and is_active;
  if not found then
    raise exception 'Compte employé inactif ou société inaccessible.';
  end if;
  insert into public.employee_presence_events (company_id, user_id, status)
  values (p_company_id, auth.uid(), p_presence);
end;
$$;

create function public.create_company_invite(
  p_company_id uuid,
  p_role public.company_role,
  p_email text default null,
  p_valid_for interval default interval '7 days'
)
returns text
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_token text := encode(gen_random_bytes(32), 'hex');
begin
  if not public.has_company_role(p_company_id, array['admin_societe']::public.company_role[]) then
    raise exception 'Seul l’administrateur de cette société peut inviter un employé.';
  end if;
  if p_role not in ('chef_agence', 'chauffeur_convoyeur', 'dispatcheur') then
    raise exception 'Rôle employé invalide.';
  end if;
  if p_valid_for <= interval '0 seconds' or p_valid_for > interval '30 days' then
    raise exception 'La durée du lien doit être comprise entre 1 seconde et 30 jours.';
  end if;
  insert into public.company_invites (
    company_id, token_hash, invited_email, role, expires_at, created_by
  )
  values (
    p_company_id, encode(digest(v_token, 'sha256'), 'hex'),
    nullif(lower(trim(p_email)), ''), p_role, now() + p_valid_for, auth.uid()
  );
  return v_token;
end;
$$;

create function public.accept_company_invite(
  p_token text,
  p_full_name text,
  p_phone text default null
)
returns uuid
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_user_id uuid := auth.uid();
  v_invite public.company_invites%rowtype;
  v_email text;
begin
  if v_user_id is null then
    raise exception 'Créez ou ouvrez un compte avant d’accepter le lien.';
  end if;
  select lower(u.email) into v_email
  from auth.users u where u.id = v_user_id;
  select * into v_invite
  from public.company_invites i
  where i.token_hash = encode(digest(p_token, 'sha256'), 'hex')
    and i.used_at is null and i.expires_at > now()
  for update;
  if not found then
    raise exception 'Lien d’invitation invalide, expiré ou déjà utilisé.';
  end if;
  if v_invite.invited_email is not null and v_invite.invited_email <> v_email then
    raise exception 'Ce lien a été envoyé à une autre adresse e-mail.';
  end if;
  if length(trim(coalesce(p_full_name, ''))) < 2 then
    raise exception 'Le nom complet est obligatoire.';
  end if;
  insert into public.profiles (user_id, full_name, phone)
  values (v_user_id, trim(p_full_name), nullif(trim(p_phone), ''))
  on conflict (user_id) do update
    set full_name = excluded.full_name,
        phone = coalesce(excluded.phone, public.profiles.phone);
  insert into public.company_members (company_id, user_id, role)
  values (v_invite.company_id, v_user_id, v_invite.role);
  update public.company_invites
  set used_by = v_user_id, used_at = now()
  where id = v_invite.id;
  return v_invite.company_id;
end;
$$;

create function public.create_guest_booking(
  p_trip_id uuid,
  p_seat_number text,
  p_passenger_name text,
  p_passenger_phone text
)
returns public.bookings
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_trip public.trips%rowtype;
  v_route public.routes%rowtype;
  v_booking public.bookings%rowtype;
begin
  if length(trim(coalesce(p_passenger_name, ''))) < 2
     or length(trim(coalesce(p_passenger_phone, ''))) < 6
     or length(trim(coalesce(p_seat_number, ''))) < 1 then
    raise exception 'Informations passager ou siège invalides.';
  end if;
  select * into v_trip
  from public.trips t
  where t.id = p_trip_id and t.status in ('planned', 'boarding')
    and t.departure_at > now()
  for update;
  if not found then
    raise exception 'Départ introuvable ou fermé à la réservation.';
  end if;
  select * into v_route from public.routes r
  where r.id = v_trip.route_id and r.company_id = v_trip.company_id and r.is_active;
  if not found then
    raise exception 'Ligne indisponible.';
  end if;
  if p_seat_number !~ '^[0-9]{1,3}$'
     or p_seat_number::integer < 1
     or p_seat_number::integer > v_trip.seat_count then
    raise exception 'Numéro de siège invalide.';
  end if;
  insert into public.bookings (
    company_id, trip_id, passenger_user_id, passenger_name, passenger_phone,
    seat_number, fare_xof, status
  )
  values (
    v_trip.company_id, v_trip.id, auth.uid(), trim(p_passenger_name),
    trim(p_passenger_phone), trim(p_seat_number), v_trip.fare_xof, 'pending_payment'
  )
  returning * into v_booking;
  return v_booking;
exception
  when unique_violation then
    raise exception 'Ce siège vient d’être réservé. Choisissez un autre siège.';
end;
$$;

create function public.is_super_admin()
returns boolean
language sql stable
set search_path = public, pg_temp
as $$
  select coalesce((auth.jwt() -> 'app_metadata' ->> 'role') = 'super_admin', false);
$$;

-- Create a profile for each Supabase Auth account; no role is accepted from user metadata.
create function public.handle_new_auth_user()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  insert into public.profiles (user_id, full_name, phone)
  values (
    new.id,
    coalesce(new.raw_user_meta_data ->> 'full_name', ''),
    nullif(new.phone, '')
  )
  on conflict (user_id) do nothing;
  return new;
end;
$$;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_auth_user();

-- Keep updated_at consistent.
do $$
declare t text;
begin
  foreach t in array array[
    'companies', 'profiles', 'company_members', 'agencies', 'vehicles', 'routes',
    'trips', 'bookings', 'payments', 'payment_settings', 'subscriptions',
    'packages', 'discussion_messages', 'meetings', 'freight_missions',
    'return_freight_offers'
  ] loop
    execute format('create trigger set_updated_at before update on public.%I for each row execute function public.touch_updated_at()', t);
  end loop;
end;
$$;

-- Enable RLS on every tenant-scoped table.
alter table public.companies enable row level security;
alter table public.profiles enable row level security;
alter table public.company_members enable row level security;
alter table public.company_invites enable row level security;
alter table public.agencies enable row level security;
alter table public.vehicles enable row level security;
alter table public.routes enable row level security;
alter table public.trips enable row level security;
alter table public.bookings enable row level security;
alter table public.payments enable row level security;
alter table public.payment_settings enable row level security;
alter table public.subscriptions enable row level security;
alter table public.cash_entries enable row level security;
alter table public.employee_presence_events enable row level security;
alter table public.gps_positions enable row level security;
alter table public.alerts enable row level security;
alter table public.packages enable row level security;
alter table public.discussion_messages enable row level security;
alter table public.discussion_reports enable row level security;
alter table public.meetings enable row level security;
alter table public.meeting_participants enable row level security;
alter table public.fuel_expenses enable row level security;
alter table public.freight_missions enable row level security;
alter table public.return_freight_offers enable row level security;
alter table public.return_freight_rates enable row level security;

create policy "companies public active or member read" on public.companies
  for select to anon, authenticated
  using (is_active or public.is_company_member(id));
create policy "company admins update company" on public.companies
  for update to authenticated
  using (public.has_company_role(id, array['admin_societe']::public.company_role[]))
  with check (public.has_company_role(id, array['admin_societe']::public.company_role[]));

create policy "profiles own or coworker read" on public.profiles
  for select to authenticated using (public.can_view_profile(user_id));
create policy "profiles self update" on public.profiles
  for update to authenticated using (user_id = auth.uid())
  with check (user_id = auth.uid());

create policy "members same company read" on public.company_members
  for select to authenticated using (public.is_company_member(company_id));
create policy "admins add members" on public.company_members
  for insert to authenticated
  with check (public.has_company_role(company_id, array['admin_societe']::public.company_role[]));
create policy "admins update members" on public.company_members
  for update to authenticated
  using (public.has_company_role(company_id, array['admin_societe']::public.company_role[]))
  with check (public.has_company_role(company_id, array['admin_societe']::public.company_role[]));
create policy "admins remove members" on public.company_members
  for delete to authenticated
  using (public.has_company_role(company_id, array['admin_societe']::public.company_role[]));
create policy "company admins read invites" on public.company_invites
  for select to authenticated
  using (public.has_company_role(company_id, array['admin_societe']::public.company_role[]));

create policy "agencies company read" on public.agencies
  for select to authenticated using (public.is_company_member(company_id));
create policy "admins manage agencies" on public.agencies
  for all to authenticated
  using (public.has_company_role(company_id, array['admin_societe']::public.company_role[]))
  with check (public.has_company_role(company_id, array['admin_societe']::public.company_role[]));

create policy "vehicles members read" on public.vehicles
  for select to authenticated using (public.is_company_member(company_id));
create policy "admins manage vehicles" on public.vehicles
  for all to authenticated
  using (public.has_company_role(company_id, array['admin_societe']::public.company_role[]))
  with check (public.has_company_role(company_id, array['admin_societe']::public.company_role[]));

create policy "active routes public read" on public.routes
  for select to anon, authenticated
  using (
    public.is_company_member(company_id)
    or (
      is_active and exists (
        select 1 from public.companies c
        where c.id = routes.company_id and c.is_active
      )
    )
  );
create policy "admins dispatchers manage routes" on public.routes
  for all to authenticated
  using (public.has_company_role(company_id, array['admin_societe','dispatcheur']::public.company_role[]))
  with check (public.has_company_role(company_id, array['admin_societe','dispatcheur']::public.company_role[]));

create policy "scheduled trips public read" on public.trips
  for select to anon, authenticated
  using (
    (
      status in ('planned', 'boarding')
      and exists (
        select 1 from public.companies c
        where c.id = trips.company_id and c.is_active
      )
      and exists (
        select 1 from public.routes r
        where r.id = trips.route_id
          and r.company_id = trips.company_id
          and r.is_active
      )
    )
    or public.is_company_member(company_id)
  );
create policy "admins agency and dispatch manage trips" on public.trips
  for all to authenticated
  using (public.has_company_role(company_id, array['admin_societe','chef_agence','dispatcheur']::public.company_role[]))
  with check (public.has_company_role(company_id, array['admin_societe','chef_agence','dispatcheur']::public.company_role[]));

create policy "company staff and passenger read bookings" on public.bookings
  for select to authenticated
  using (public.is_company_member(company_id) or passenger_user_id = auth.uid());
create policy "company admins update bookings" on public.bookings
  for update to authenticated
  using (public.has_company_role(company_id, array['admin_societe','chef_agence']::public.company_role[]))
  with check (public.has_company_role(company_id, array['admin_societe','chef_agence']::public.company_role[]));

create policy "company admins read payments" on public.payments
  for select to authenticated using (public.has_company_role(company_id, array['admin_societe']::public.company_role[]));
create policy "company admins read payment settings" on public.payment_settings
  for select to authenticated using (public.has_company_role(company_id, array['admin_societe']::public.company_role[]));
create policy "company admins manage payment settings" on public.payment_settings
  for all to authenticated
  using (public.has_company_role(company_id, array['admin_societe']::public.company_role[]))
  with check (public.has_company_role(company_id, array['admin_societe']::public.company_role[]));

create policy "company admins read subscriptions" on public.subscriptions
  for select to authenticated using (public.has_company_role(company_id, array['admin_societe']::public.company_role[]));
create policy "super admins validate subscriptions" on public.subscriptions
  for update to authenticated using (public.is_super_admin())
  with check (public.is_super_admin());

create policy "agency staff read cash" on public.cash_entries
  for select to authenticated
  using (
    public.has_company_role(company_id, array['admin_societe']::public.company_role[])
    or (
      public.has_company_role(company_id, array['chef_agence']::public.company_role[])
      and exists (
        select 1 from public.company_members m
        where m.company_id = cash_entries.company_id
          and m.user_id = auth.uid()
          and m.agency_id = cash_entries.agency_id
          and m.is_active
      )
    )
  );
create policy "agency staff create own cash entries" on public.cash_entries
  for insert to authenticated
  with check (
    created_by = auth.uid()
    and (
      public.has_company_role(company_id, array['admin_societe']::public.company_role[])
      or (
        public.has_company_role(company_id, array['chef_agence']::public.company_role[])
        and exists (
          select 1 from public.company_members m
          where m.company_id = cash_entries.company_id
            and m.user_id = auth.uid()
            and m.agency_id = cash_entries.agency_id
            and m.is_active
        )
      )
    )
  );

create policy "members read presence events" on public.employee_presence_events
  for select to authenticated
  using (public.is_company_member(company_id) or status = 'open');
create policy "admins read gps" on public.gps_positions
  for select to authenticated
  using (public.has_company_role(company_id, array['admin_societe','dispatcheur']::public.company_role[]));
create policy "drivers add own gps" on public.gps_positions
  for insert to authenticated
  with check (
    user_id = auth.uid()
    and public.has_company_role(company_id, array['chauffeur_convoyeur']::public.company_role[])
  );
create policy "members read alerts" on public.alerts
  for select to authenticated using (public.is_company_member(company_id));
create policy "members create alerts" on public.alerts
  for insert to authenticated
  with check (created_by = auth.uid() and public.is_company_member(company_id));
create policy "admins acknowledge alerts" on public.alerts
  for update to authenticated
  using (public.has_company_role(company_id, array['admin_societe']::public.company_role[]))
  with check (public.has_company_role(company_id, array['admin_societe']::public.company_role[]));

create policy "agency members read packages" on public.packages
  for select to authenticated using (public.is_company_member(company_id));
create policy "agency members create packages" on public.packages
  for insert to authenticated
  with check (public.has_company_role(company_id, array['admin_societe','chef_agence','chauffeur_convoyeur']::public.company_role[]));
create policy "agency members update packages" on public.packages
  for update to authenticated
  using (public.has_company_role(company_id, array['admin_societe','chef_agence','chauffeur_convoyeur']::public.company_role[]))
  with check (public.has_company_role(company_id, array['admin_societe','chef_agence','chauffeur_convoyeur']::public.company_role[]));

create policy "company members read messages" on public.discussion_messages
  for select to authenticated using (public.is_company_member(company_id));
create policy "company members send messages" on public.discussion_messages
  for insert to authenticated
  with check (author_user_id = auth.uid() and public.is_company_member(company_id));
create policy "admins pin messages" on public.discussion_messages
  for update to authenticated using (public.has_company_role(company_id, array['admin_societe']::public.company_role[]))
  with check (public.has_company_role(company_id, array['admin_societe']::public.company_role[]));

create policy "company members read reports" on public.discussion_reports
  for select to authenticated using (public.is_company_member(company_id));
create policy "company members create reports" on public.discussion_reports
  for insert to authenticated
  with check (author_user_id = auth.uid() and public.is_company_member(company_id));

create policy "company members read meetings" on public.meetings
  for select to authenticated using (public.is_company_member(company_id));
create policy "admins and agency chiefs create meetings" on public.meetings
  for insert to authenticated
  with check (
    created_by = auth.uid()
    and public.has_company_role(company_id, array['admin_societe','chef_agence']::public.company_role[])
  );
create policy "meeting creators update meetings" on public.meetings
  for update to authenticated
  using (
    created_by = auth.uid()
    and public.has_company_role(company_id, array['admin_societe','chef_agence']::public.company_role[])
  )
  with check (
    created_by = auth.uid()
    and public.has_company_role(company_id, array['admin_societe','chef_agence']::public.company_role[])
  );
create policy "members read meeting attendees" on public.meeting_participants
  for select to authenticated using (public.is_company_member(company_id));
create policy "members manage own attendance" on public.meeting_participants
  for all to authenticated
  using (user_id = auth.uid() and public.is_company_member(company_id))
  with check (user_id = auth.uid() and public.is_company_member(company_id));

create policy "drivers and admins read fuel" on public.fuel_expenses
  for select to authenticated
  using (
    public.is_company_member(company_id)
    and (
      public.has_company_role(company_id, array['admin_societe']::public.company_role[])
      or driver_user_id = auth.uid()
    )
  );
create policy "drivers submit own fuel" on public.fuel_expenses
  for insert to authenticated
  with check (
    driver_user_id = auth.uid()
    and public.has_company_role(company_id, array['chauffeur_convoyeur']::public.company_role[])
  );
create policy "dispatchers and admins manage freight missions" on public.freight_missions
  for all to authenticated
  using (public.has_company_role(company_id, array['admin_societe','dispatcheur']::public.company_role[]))
  with check (public.has_company_role(company_id, array['admin_societe','dispatcheur']::public.company_role[]));
create policy "company members read private freight rates" on public.return_freight_rates
  for select to authenticated using (public.is_company_member(company_id));
create policy "dispatchers manage private freight rates" on public.return_freight_rates
  for all to authenticated
  using (public.has_company_role(company_id, array['admin_societe','dispatcheur']::public.company_role[]))
  with check (public.has_company_role(company_id, array['admin_societe','dispatcheur']::public.company_role[]));
create policy "company members read their private freight offers" on public.return_freight_offers
  for select to authenticated
  using (public.is_company_member(company_id) or status = 'open');
create policy "dispatchers manage their freight offers" on public.return_freight_offers
  for all to authenticated
  using (public.has_company_role(company_id, array['admin_societe','dispatcheur']::public.company_role[]))
  with check (public.has_company_role(company_id, array['admin_societe','dispatcheur']::public.company_role[]));

-- Public company-logo bucket. The first object path segment must be company UUID.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'company-logos', 'company-logos', true, 524288,
  array['image/png', 'image/jpeg', 'image/webp']
)
on conflict (id) do update
set public = excluded.public,
    file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;

create function public.can_manage_company_logo(p_object_name text)
returns boolean
language plpgsql stable security definer
set search_path = public, pg_temp
as $$
declare
  v_company_id uuid;
begin
  begin
    v_company_id := split_part(p_object_name, '/', 1)::uuid;
  exception when invalid_text_representation then
    return false;
  end;
  return public.has_company_role(v_company_id, array['admin_societe']::public.company_role[]);
end;
$$;

create policy "public can view company logos" on storage.objects
  for select to anon, authenticated
  using (bucket_id = 'company-logos');
create policy "company admins upload logos" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'company-logos' and public.can_manage_company_logo(name));
create policy "company admins update logos" on storage.objects
  for update to authenticated
  using (bucket_id = 'company-logos' and public.can_manage_company_logo(name))
  with check (bucket_id = 'company-logos' and public.can_manage_company_logo(name));
create policy "company admins delete logos" on storage.objects
  for delete to authenticated
  using (bucket_id = 'company-logos' and public.can_manage_company_logo(name));

-- Expose only selected tables to Supabase's PostgREST API. RLS still applies.
grant usage on schema public to anon, authenticated;
revoke all on public.companies, public.profiles, public.company_members,
  public.company_invites, public.agencies, public.vehicles, public.routes,
  public.trips, public.bookings, public.payments, public.payment_settings,
  public.subscriptions, public.cash_entries, public.employee_presence_events,
  public.gps_positions, public.alerts, public.packages, public.discussion_messages,
  public.discussion_reports, public.meetings, public.meeting_participants,
  public.fuel_expenses, public.freight_missions, public.return_freight_offers,
  public.return_freight_rates, public.return_freight_marketplace,
  public.portal_companies, public.portal_payment_methods, public.company_admin_details
from anon, authenticated;
grant select on public.portal_companies to anon, authenticated;
grant select on public.portal_payment_methods to anon, authenticated;
grant select on public.company_admin_details to authenticated;
grant select (id, company_id, origin_city, destination_city, corridor, distance_km,
  fare_xof, fare_usd, origin_station, destination_station, is_active)
  on public.routes to anon, authenticated;
grant select (id, company_id, route_id, departure_at, arrival_at, departure_station,
  status, fare_xof, seat_count)
  on public.trips to anon, authenticated;
grant select on public.profiles, public.company_members,
  public.company_invites,
  public.agencies, public.vehicles,
  public.bookings, public.payments, public.payment_settings, public.subscriptions,
  public.cash_entries, public.employee_presence_events, public.gps_positions,
  public.alerts, public.packages, public.discussion_messages,
  public.discussion_reports, public.meetings, public.meeting_participants,
  public.fuel_expenses, public.freight_missions, public.return_freight_offers,
  public.return_freight_rates
to authenticated;
grant insert, update, delete on public.company_members, public.agencies,
  public.vehicles, public.routes, public.trips, public.bookings,
  public.payment_settings, public.cash_entries, public.alerts, public.packages,
  public.discussion_messages, public.discussion_reports, public.meetings,
  public.meeting_participants, public.fuel_expenses, public.freight_missions,
  public.return_freight_offers, public.return_freight_rates
to authenticated;
grant select on public.return_freight_marketplace to authenticated;
grant update on public.subscriptions to authenticated;
grant select (id, company_code, slug, name, ceo_name, support_phone, country,
  currency, logo_path, is_active, created_at, updated_at)
  on public.companies to authenticated;
grant update (name, ceo_name, support_phone, country, currency, logo_path)
  on public.companies to authenticated;
grant update (full_name, phone) on public.profiles to authenticated;

revoke all on function public.create_company_with_owner(text, text, text, text, text) from public;
grant execute on function public.create_company_with_owner(text, text, text, text, text) to authenticated;
revoke all on function public.set_my_presence(uuid, public.employee_status) from public;
grant execute on function public.set_my_presence(uuid, public.employee_status) to authenticated;
revoke all on function public.create_company_invite(uuid, public.company_role, text, interval) from public;
grant execute on function public.create_company_invite(uuid, public.company_role, text, interval) to authenticated;
revoke all on function public.accept_company_invite(text, text, text) from public;
grant execute on function public.accept_company_invite(text, text, text) to authenticated;
revoke all on function public.create_guest_booking(uuid, text, text, text) from public;
grant execute on function public.create_guest_booking(uuid, text, text, text) to anon, authenticated;
grant execute on function public.is_company_member(uuid),
  public.has_company_role(uuid, public.company_role[]),
  public.can_view_profile(uuid),
  public.is_super_admin(),
  public.can_manage_company_logo(text)
to anon, authenticated;

-- Realtime publications for live dashboard/chat updates.
alter publication supabase_realtime add table public.company_members;
alter publication supabase_realtime add table public.employee_presence_events;
alter publication supabase_realtime add table public.gps_positions;
alter publication supabase_realtime add table public.alerts;
alter publication supabase_realtime add table public.discussion_messages;
alter publication supabase_realtime add table public.discussion_reports;
alter publication supabase_realtime add table public.meetings;
alter publication supabase_realtime add table public.meeting_participants;
alter publication supabase_realtime add table public.trips;
alter publication supabase_realtime add table public.bookings;
