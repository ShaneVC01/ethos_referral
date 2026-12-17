-- 0023_registration_domains.sql
-- Who may register is now a list an Administrator keeps in Settings, Users, not one hard coded address.
-- Behavioural change, additive: a new table, three api functions and a new body for registration_refusal.
--
-- The list is read only when someone REGISTERS (the Auth hook and the trigger on auth.users both call
-- registration_refusal). Removing a domain never touches an existing account, so nobody is signed out or deactivated.
-- app_settings.allowed_email_domain is no longer read. It stays in place (no data is dropped) and seeds the list below.

create table public.registration_domains (
  domain text primary key
    check (domain = lower(domain) and domain ~ '^[a-z0-9]([a-z0-9.-]*[a-z0-9])?\.[a-z]{2,}$'),
  created_at timestamptz not null default now()
);

alter table public.registration_domains enable row level security;
revoke all on public.registration_domains from anon, authenticated;
grant select on public.registration_domains to authenticated;
create policy select_registration_domains on public.registration_domains
  for select to authenticated using ((select public.authorize('users.manage')));

-- Keep what is configured today, so registration works the same straight after this migration.
insert into public.registration_domains (domain)
select s.allowed_email_domain from public.app_settings s where s.id = 'default'
on conflict do nothing;

-- ---------------------------------------------------------------------------
-- The rule itself. Same contract as before: null when the address may register, otherwise the message to show.
-- Exact match on the part after the @, so evil-ethosorthodontics.com.au never passes. The very first user (any domain)
-- is still decided by bootstrap_completed. The message does not list the domains.
-- ---------------------------------------------------------------------------
create or replace function public.registration_refusal(p_email text)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_boot boolean;
  v_email text := lower(btrim(coalesce(p_email, '')));
begin
  select s.bootstrap_completed into v_boot from public.app_settings s where s.id = 'default';

  if v_email = '' or position('@' in v_email) = 0 then
    return 'A valid email address is required.';
  end if;
  if not coalesce(v_boot, false) then
    return null;                                           -- the very first user, from any domain
  end if;
  if not exists (select 1 from public.registration_domains d where d.domain = split_part(v_email, '@', 2)) then
    return 'Registration is limited to approved email domains. Ask your administrator if yours should be added.';
  end if;
  return null;
end;
$$;

-- ---------------------------------------------------------------------------
-- api.registration_domains_list / _add / _remove. Administrators only (users.manage).
-- ---------------------------------------------------------------------------
create or replace function api.registration_domains_list()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform public.require_permission('users.manage');
  return jsonb_build_object('items', coalesce((
    select jsonb_agg(jsonb_build_object('domain', d.domain, 'createdAt', d.created_at) order by d.domain)
    from public.registration_domains d
  ), '[]'::jsonb));
end;
$$;
revoke all on function api.registration_domains_list() from public, anon;
grant execute on function api.registration_domains_list() to authenticated;

create or replace function api.registration_domain_add(p_domain text)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  -- People type "@example.com" or paste an address. Keep only the domain, lower case.
  v_domain text := lower(btrim(regexp_replace(coalesce(p_domain, ''), '^.*@', '')));
begin
  perform public.require_permission('users.manage');

  if v_domain !~ '^[a-z0-9]([a-z0-9.-]*[a-z0-9])?\.[a-z]{2,}$' then
    raise exception 'Enter a domain such as example.com.' using errcode = '22023';
  end if;

  insert into public.registration_domains (domain) values (v_domain);
  perform public.write_audit('settings_updated', 'registration_domain', v_domain,
    'Registration allowed for ' || v_domain || ' addresses');
exception when unique_violation then
  raise exception '% is already on the list.', v_domain using errcode = '23505';
end;
$$;
revoke all on function api.registration_domain_add(text) from public, anon;
grant execute on function api.registration_domain_add(text) to authenticated;

create or replace function api.registration_domain_remove(p_domain text)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_domain text := lower(btrim(coalesce(p_domain, '')));
begin
  perform public.require_permission('users.manage');

  delete from public.registration_domains where domain = v_domain;
  if not found then
    raise exception 'That domain is not on the list.' using errcode = 'P0002';
  end if;
  perform public.write_audit('settings_updated', 'registration_domain', v_domain,
    'Registration no longer allowed for ' || v_domain || ' addresses. Existing accounts are not affected');
end;
$$;
revoke all on function api.registration_domain_remove(text) from public, anon;
grant execute on function api.registration_domain_remove(text) to authenticated;
