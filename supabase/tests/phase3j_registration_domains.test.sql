-- phase3j_registration_domains.test.sql: the list of domains that may register (migration 0023).
-- Self contained and rolled back. Fixture users ...d1 (admin) and ...d2 (agent).

do $$
begin
  if not (select bootstrap_completed from public.app_settings where id = 'default') then
    insert into auth.users (id, email, raw_user_meta_data)
    values ('00000000-0000-0000-0000-0000000000f4', 'founder14@fixture.test', '{"full_name":"Fixture Founder Fourteen"}');
  end if;
end $$;
insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-0000-0000-0000000000f1', 'domains.admin@ethosorthodontics.com.au', '{"full_name":"Domains Admin"}'),
  ('00000000-0000-0000-0000-0000000000f2', 'domains.agent@ethosorthodontics.com.au', '{"full_name":"Domains Agent"}');
update public.profiles set role_key = 'admin' where auth_user_id = '00000000-0000-0000-0000-0000000000f1';

-- Seeded from the old single setting, so registration works as before.
select pg_temp.check_true(exists (select 1 from public.registration_domains where domain = 'ethosorthodontics.com.au'), '1.1 the old domain is seeded into the list');

-- The rule reads the list.
select pg_temp.check_true(public.registration_refusal('Bea@EthosOrthodontics.com.au') is null, '2.1 a listed domain may register, any case');
select pg_temp.check_true(public.registration_refusal('x@clinic.example') is not null, '2.2 an unlisted domain is refused');
select pg_temp.check_true(public.registration_refusal('x@evil-ethosorthodontics.com.au') is not null, '2.3 a look alike domain is refused');
select pg_temp.check_true(public.registration_refusal('x@ethosorthodontics.com.au.evil.test') is not null, '2.4 a longer domain that starts with a listed one is refused');
select pg_temp.check_true(public.registration_refusal('no-at-sign') is not null, '2.5 an address with no @ is refused');
select pg_temp.check_true(position('ethosorthodontics' in public.registration_refusal('x@clinic.example')) = 0, '2.6 the refusal does not list the domains');

-- Only a user manager may touch the list.
select pg_temp.as_anon();
select pg_temp.expect_error($$select api.registration_domains_list()$$, '42501', '3.1 anon cannot list domains');
select pg_temp.expect_error($$select api.registration_domain_add('a.example')$$, '42501', '3.2 anon cannot add a domain');

select pg_temp.as_user('00000000-0000-0000-0000-0000000000f2');
select pg_temp.expect_error($$select api.registration_domains_list()$$, '42501', '3.3 an agent cannot list domains');
select pg_temp.expect_error($$select api.registration_domain_add('a.example')$$, '42501', '3.4 an agent cannot add a domain');
select pg_temp.expect_error($$select api.registration_domain_remove('ethosorthodontics.com.au')$$, '42501', '3.5 an agent cannot remove a domain');
select pg_temp.check_true((select count(*) from public.registration_domains) = 0, '3.6 row level security hides the table from an agent');

-- An administrator keeps the list.
select pg_temp.as_user('00000000-0000-0000-0000-0000000000f1');
select api.registration_domain_add('  @Clinic.Example ');
select pg_temp.check_true(exists (select 1 from public.registration_domains where domain = 'clinic.example'), '4.1 adding trims, strips @ and lower cases');
select pg_temp.expect_error($$select api.registration_domain_add('clinic.example')$$, '23505', '4.2 a duplicate is refused in plain language');
select pg_temp.expect_error($$select api.registration_domain_add('not a domain')$$, '22023', '4.3 a bad domain is refused');
select pg_temp.expect_error($$select api.registration_domain_add('localhost')$$, '22023', '4.4 a name with no dot is refused');
select pg_temp.check_true((api.registration_domains_list() -> 'items' -> 0 ->> 'domain') = 'clinic.example', '4.5 the list is sorted and returned');
select pg_temp.check_true((select count(*) from public.audit_log where entity_type = 'registration_domain' and entity_id = 'clinic.example') = 1, '4.6 adding is audited');

-- The change is live for the next registration, then removal closes it again.
select pg_temp.as_owner();
select pg_temp.check_true(public.registration_refusal('x@clinic.example') is null, '5.1 the new domain may register');
select pg_temp.as_user('00000000-0000-0000-0000-0000000000f1');
select api.registration_domain_remove('clinic.example');
select pg_temp.as_owner();
select pg_temp.check_true(public.registration_refusal('x@clinic.example') is not null, '5.2 a removed domain is refused again');

-- Removing a domain never touches an existing account.
select pg_temp.as_user('00000000-0000-0000-0000-0000000000f1');
select api.registration_domain_remove('ethosorthodontics.com.au');
select pg_temp.as_owner();
select pg_temp.check_true((select count(*) from public.profiles where status = 'active') >= 1, '6.1 existing accounts stay active after the last domain is removed');
select pg_temp.check_true(public.registration_refusal('Bea@EthosOrthodontics.com.au') is not null, '6.2 with no domains nobody new can register');
select pg_temp.as_user('00000000-0000-0000-0000-0000000000f1');
select pg_temp.expect_error($$select api.registration_domain_remove('ethosorthodontics.com.au')$$, 'P0002', '6.3 removing a domain that is not listed says so');
