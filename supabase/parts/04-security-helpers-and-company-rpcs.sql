-- PART 4/8: 04-security-helpers-and-company-rpcs.sql
-- Execute all parts in numerical order, each once, in the same Supabase SQL Editor project.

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
