-- PART 7/8: 07-operations-and-discussion-policies.sql
-- Execute all parts in numerical order, each once, in the same Supabase SQL Editor project.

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
