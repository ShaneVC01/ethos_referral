-- phase4d_inbox_read.test.sql
-- Inbox read tracking (migration 0045): the first reader flags a reply read for everyone, and unreadOnly hides read replies.
-- Self contained. Fixture ids e1 and e2, patient surname Zzread.

do $$
begin
  if not (select bootstrap_completed from public.app_settings where id = 'default') then
    insert into auth.users (id, email, raw_user_meta_data)
    values ('00000000-0000-0000-0000-0000000000e0', 'founder4d@fixture.test', '{"full_name":"Fixture Founder"}');
  end if;
end $$;

insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-0000-0000-0000000000e1', 'a4d.fixture@ethosorthodontics.com.au', '{"full_name":"Aa FourD"}'),
  ('00000000-0000-0000-0000-0000000000e2', 'b4d.fixture@ethosorthodontics.com.au', '{"full_name":"Bb FourD"}');
update public.profiles set role_key = 'agent' where auth_user_id in ('00000000-0000-0000-0000-0000000000e1', '00000000-0000-0000-0000-0000000000e2');

create temp table t_d (k text, v text);
grant all on t_d to public;

insert into public.sms_messages (direction, body, from_phone, status, needs_review)
values ('inbound', 'Zzread one', '0412000999', 'delivered', true), ('inbound', 'Zzread two', '0412000998', 'delivered', true);
insert into t_d select 'm1', id::text from public.sms_messages where body = 'Zzread one';
insert into t_d select 'm2', id::text from public.sms_messages where body = 'Zzread two';

create function pg_temp.unread(p_search text) returns integer language sql as $$
  select (api.sms_list(jsonb_build_object('direction', 'inbound', 'needsReview', true, 'unreadOnly', true, 'search', p_search)) ->> 'total')::integer
$$;
grant execute on function pg_temp.unread(text) to public;

select pg_temp.as_user('00000000-0000-0000-0000-0000000000e1');
select pg_temp.check_true(pg_temp.unread('Zzread') = 2, '1.1 new replies are unread');
select pg_temp.check_true(api.sms_mark_read(array[(select v from t_d where k = 'm1')::uuid]) = 1, '1.2 the first reader flags a reply read');
select pg_temp.as_user('00000000-0000-0000-0000-0000000000e2');
select pg_temp.check_true(pg_temp.unread('Zzread') = 1, '1.3 it is read for everyone');
select pg_temp.check_true(api.sms_mark_read(array[(select v from t_d where k = 'm1')::uuid]) = 0, '1.4 a second reader changes nothing');
select pg_temp.as_owner();
select pg_temp.check_true((select read_by from public.sms_messages where id = (select v from t_d where k = 'm1')::uuid)
  = (select id from public.profiles where auth_user_id = '00000000-0000-0000-0000-0000000000e1'), '1.5 the first reader is recorded');
select pg_temp.as_user('00000000-0000-0000-0000-0000000000e2');
select pg_temp.check_true(((api.sms_list(jsonb_build_object('search', 'Zzread one')) -> 'items' -> 0) ->> 'readAt') is not null
  and ((api.sms_list(jsonb_build_object('search', 'Zzread two')) -> 'items' -> 0) ->> 'readAt') is null, '1.6 the list returns readAt');
select pg_temp.as_anon();
select pg_temp.expect_error($$select api.sms_mark_read(array[gen_random_uuid()])$$, '42501', '1.7 anon cannot mark read');
