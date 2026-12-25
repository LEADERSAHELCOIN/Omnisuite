-- PART 5/8: 05-booking-rpc-and-rls-setup.sql
-- Execute all parts in numerical order, each once, in the same Supabase SQL Editor project.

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
