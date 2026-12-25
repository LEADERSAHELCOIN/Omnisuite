-- PART 8/8: 08-storage-grants-and-realtime.sql
-- Execute all parts in numerical order, each once, in the same Supabase SQL Editor project.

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
