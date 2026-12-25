-- PART 6/8: 06-company-and-booking-policies.sql
-- Execute all parts in numerical order, each once, in the same Supabase SQL Editor project.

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
