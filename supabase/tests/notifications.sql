-- Who gets which notification, and when (migration 0026; the pick reminder has its own test, reminders.sql). Needs a local database
-- with the migrations, never the live one:
--   psql postgresql://postgres:postgres@127.0.0.1:54322/postgres -v ON_ERROR_STOP=1 -f supabase/tests/notifications.sql
-- Everything is rolled back. Stops at the first wrong case. The clock can't be moved, so the phone's time zone is: zone(12) is
-- a zone where it is between 12:00 and 13:00 now.
begin;

create function pg_temp.zone(p_hour int) returns text language sql as $$
  select case when o > 0 then 'Etc/GMT-' || o when o < 0 then 'Etc/GMT+' || -o else 'Etc/GMT' end
  from (select (p_hour - extract(hour from now() at time zone 'UTC')::int + 35) % 24 - 11 as o) x;
$$;

-- "join A, join B" or "result A out": what the player gets now; '' = nothing.
create function pg_temp.expect(p_case text, p_due text) returns void language plpgsql as $$
declare v_due text;
begin
  select coalesce(string_agg(concat_ws(' ', d.kind, d.tournament_name, d.outcome, case when d.to_pick then 'to pick' end), ', '
                             order by d.tournament_name, d.round_name), '')
  into v_due from due_notifications() d where d.user_id = '00000000-0000-0000-0000-000000000001';
  if v_due <> p_due then raise exception '%: expected "%", got "%"', p_case, p_due, v_due; end if;
end $$;

create function pg_temp.clock(p_hour int) returns void language sql as $$
  update push_devices set time_zone = pg_temp.zone(p_hour);
$$;
create function pg_temp.round(p_tournament text, p_idx int) returns uuid language sql as $$
  select r.id from rounds r join tournaments t on t.id = r.tournament_id where t.name = p_tournament and r.idx = p_idx;
$$;
create function pg_temp.lock(p_tournament text, p_idx int, p_left interval) returns void language sql as $$
  update rounds set locks_at = now() + p_left, locks_at_manual = true where id = pg_temp.round(p_tournament, p_idx);
$$;
create function pg_temp.entry(p_tournament text) returns uuid language sql as $$
  select e.id from entries e join tournaments t on t.id = e.tournament_id where t.name = p_tournament;
$$;
create function pg_temp.player(p_tournament text, p_name text) returns uuid language sql as $$
  select p.id from players p join tournaments t on t.id = p.tournament_id where t.name = p_tournament and p.name = p_name;
$$;
create function pg_temp.pick(p_tournament text, p_idx int, p_name text) returns void language sql as $$
  insert into picks (entry_id, round_id, player_id)
  values (pg_temp.entry(p_tournament), pg_temp.round(p_tournament, p_idx), pg_temp.player(p_tournament, p_name));
$$;
create function pg_temp.result(p_tournament text, p_idx int, p_name text, p_result match_result) returns void language sql as $$
  insert into player_results (player_id, round_id, result)
  values (pg_temp.player(p_tournament, p_name), pg_temp.round(p_tournament, p_idx), p_result)
  on conflict (player_id, round_id) do update set result = excluded.result;
$$;

-- One player, one phone, and three tournaments of 4 rounds without a draw: A, B and C.
insert into auth.users (id, email) values ('00000000-0000-0000-0000-000000000001', 'notifications@test.invalid');
insert into profiles (id, username) values ('00000000-0000-0000-0000-000000000001', 'notifications-test');
insert into push_allowed (user_id) values ('00000000-0000-0000-0000-000000000001');
insert into push_devices (token, user_id, environment, language, time_zone, wants, since)
values (repeat('a', 64), '00000000-0000-0000-0000-000000000001', 'sandbox', 'fr-FR', 'UTC', '{join,draw,pick,result}', now() - interval '9 days');
insert into tournaments (name, tour, draw_size, status, starts_at)
select n, 'ATP', 16, 'registration', now() from unnest(array['A', 'B', 'C']) n;
insert into rounds (tournament_id, idx, name, locks_at, locks_at_manual)
select t.id, i, 'Round ' || i, now() + interval '20 days' + i * interval '1 day', true
from tournaments t, generate_series(1, 4) i where t.name in ('A', 'B', 'C');

-- ============ Join ============
select pg_temp.lock('A', 1, '8 hours');
select pg_temp.clock(19);
select pg_temp.expect('no draw yet', '');
insert into players (tournament_id, name, added_at)
select t.id, p, now() - interval '3 days' from tournaments t, unnest(array['P1', 'P2', 'P3', 'P4', 'P5']) p where t.name in ('A', 'B', 'C');
select pg_temp.expect('the evening before, from 18:00', 'join A');
select pg_temp.clock(17);
select pg_temp.expect('the day before, too early', '');
select pg_temp.clock(3);
select pg_temp.expect('the day of the lock, at night', '');
select pg_temp.lock('A', 1, '5 hours');
select pg_temp.clock(9);
select pg_temp.expect('lock known too late for the evening before', 'join A');
select pg_temp.lock('A', 1, '1 hour 50 minutes');
select pg_temp.expect('less than 2 hours before', '');
select pg_temp.lock('A', 1, '8 hours');
select pg_temp.clock(19);
update rounds set locks_at_manual = false where id = pg_temp.round('A', 1);
select pg_temp.expect('placeholder lock', '');
update rounds set locks_at_manual = true where id = pg_temp.round('A', 1);
update push_devices set wants = '{draw,pick,result}';
select pg_temp.expect('join switched off', '');
update push_devices set wants = '{pick}';
select pg_temp.expect('an app from before this migration', '');
update push_devices set wants = '{join,draw,pick,result}';
update tournaments set test = true where name = 'A';
select pg_temp.expect('test tournament', '');
update tournaments set test = false where name = 'A';
update profiles set deleted_at = now() where id = '00000000-0000-0000-0000-000000000001';
select pg_temp.expect('deleted account', '');
update profiles set deleted_at = null where id = '00000000-0000-0000-0000-000000000001';
delete from push_allowed;
select pg_temp.expect('nobody is allowed', '');
insert into push_allowed (user_id) values ('00000000-0000-0000-0000-000000000001');

select pg_temp.lock('B', 1, '40 hours');
select pg_temp.expect('two close to one another', 'join A, join B');
select pg_temp.lock('B', 1, '80 hours');
select pg_temp.expect('the other one is more than 3 days away', 'join A');
insert into entries (tournament_id, user_id) select id, '00000000-0000-0000-0000-000000000001' from tournaments where name = 'A';
select pg_temp.expect('joined them all', '');
delete from entries where id = pg_temp.entry('A');

do $$ begin
  if (select count(*) from claim_notifications()) <> 1 then raise exception 'first claim: expected one row'; end if;
  if exists (select 1 from claim_notifications()) then raise exception 'second claim: expected nothing'; end if;
end $$;
select pg_temp.lock('B', 1, '8 hours');
update push_reminders set sent_at = now() - interval '2 days';
select pg_temp.expect('another one within 3 days', '');
update push_reminders set sent_at = now() - interval '73 hours';
select pg_temp.expect('3 days later, and never A again', 'join B');
delete from push_reminders;
update tournaments set status = 'live', late_join = true where name in ('A', 'B');
select pg_temp.expect('already started, late sign-ups on', '');
update tournaments set status = 'registration', late_join = false where name in ('A', 'B');

-- ============ Draw ============
insert into entries (tournament_id, user_id, joined_at)
select id, '00000000-0000-0000-0000-000000000001', now() - interval '5 days' from tournaments where name in ('A', 'B', 'C');
select pg_temp.lock('A', 1, '30 hours'), pg_temp.lock('B', 1, '30 hours');
select pg_temp.clock(12);
select pg_temp.expect('draws out 3 days ago', '');
update players set added_at = now() - interval '1 hour' where tournament_id in (select id from tournaments where name in ('A', 'B'));
select pg_temp.expect('two draws out', 'draw A, draw B');
select pg_temp.clock(23);
select pg_temp.expect('draws out, at night', '');
select pg_temp.clock(12);
select pg_temp.pick('B', 1, 'P1');
select pg_temp.expect('round 1 picked in one', 'draw A');
update players set added_at = null where name = 'P2' and tournament_id = (select id from tournaments where name = 'A');
select pg_temp.expect('draw from before the migration', '');
update players set added_at = now() - interval '1 hour' where added_at is null;
update entries set joined_at = now() - interval '5 minutes' where id = pg_temp.entry('A');
select pg_temp.expect('joined after the draw', '');
update entries set joined_at = now() - interval '5 days' where id = pg_temp.entry('A');
update push_devices set since = now() - interval '5 minutes';
select pg_temp.expect('notifications on after the draw', '');
update push_devices set since = now() - interval '9 days';
select pg_temp.lock('A', 1, '8 hours 30 minutes');
select pg_temp.clock(10);
select pg_temp.expect('the pick reminder comes in 5 h 30', '');
select pg_temp.lock('A', 1, '10 hours');
select pg_temp.expect('the pick reminder comes in 7 h', 'draw A');
insert into push_reminders (user_id, kind, round_id) values ('00000000-0000-0000-0000-000000000001', 'draw', pg_temp.round('A', 1));
update push_reminders set sent_at = now() - interval '2 hours';
select pg_temp.expect('draw already said', '');

-- ============ Pick: after a draw notification on the same round, and it never waits for the others ============
select pg_temp.lock('A', 1, '2 hours');
select pg_temp.expect('pick reminder', 'pick A');
update push_reminders set sent_at = now();
select pg_temp.expect('pick reminder, just after another notification', 'pick A');
update push_devices set wants = '{join,result}';
select pg_temp.expect('picks switched off', '');
update push_devices set wants = '{join,draw,pick,result}';
delete from push_reminders;

-- ============ Result ============
select pg_temp.clock(12);
select pg_temp.pick('A', 1, 'P1'), pg_temp.pick('C', 1, 'P1');
update tournaments set status = 'live' where name in ('A', 'B', 'C');
select pg_temp.lock(t, 1, '-5 hours'), pg_temp.lock(t, 2, '20 hours') from unnest(array['A', 'B', 'C']) t;
select pg_temp.expect('match not over', '');
select pg_temp.result('A', 1, 'P1', 'won');
select pg_temp.expect('through, and the next round is to pick', 'result A through to pick');
select pg_temp.pick('A', 2, 'P3');
select pg_temp.expect('through, and the next round has a pick', 'result A through');
select pg_temp.clock(2);
select pg_temp.expect('a result, at night', '');
select pg_temp.clock(12);
select pg_temp.result('B', 1, 'P1', 'lost');
select pg_temp.expect('two results', 'result A through, result B out');
update push_devices set wants = '{join,draw,pick}';
select pg_temp.expect('results switched off', '');
update push_devices set wants = '{join,draw,pick,result}', since = now();
select pg_temp.expect('notifications on after the results', '');
update push_devices set since = now() - interval '9 days';
update player_results set decided_at = null;
select pg_temp.expect('results from before the migration', '');
update player_results set decided_at = now() - interval '3 days';
select pg_temp.expect('results of 3 days ago', '');
update player_results set decided_at = now();
insert into push_reminders (user_id, kind, round_id, sent_at)
values ('00000000-0000-0000-0000-000000000001', 'pick', pg_temp.round('C', 3), now() - interval '30 minutes');
select pg_temp.expect('another notification 30 minutes ago', '');
delete from push_reminders;

do $$ begin
  if (select count(*) from claim_notifications()) <> 2 then raise exception 'results: expected two rows'; end if;
end $$;
update push_reminders set sent_at = now() - interval '1 day';
select pg_temp.result('A', 1, 'P1', 'lost'), pg_temp.result('B', 1, 'P1', 'won');
select pg_temp.expect('results corrected', '');
delete from player_results where player_id = pg_temp.player('A', 'P1');
select pg_temp.result('A', 1, 'P1', 'won');
select pg_temp.expect('result removed, then entered again', '');

-- Round 2 is played before my match of round 1 is over: wait for it.
delete from push_reminders;
delete from player_results;
select pg_temp.lock('A', 2, '-1 hour');
select pg_temp.result('A', 2, 'P3', 'won');
select pg_temp.expect('round 2 won, round 1 not over', '');
select pg_temp.result('A', 1, 'P1', 'won');
select pg_temp.expect('both won', 'result A through, result A through to pick');
select pg_temp.result('A', 1, 'P1', 'lost');
select pg_temp.expect('out in round 1, whatever round 2 says', 'result A out');
delete from player_results;
select pg_temp.result('A', 1, 'P1', 'won'), pg_temp.result('A', 1, 'P3', 'lost');
select pg_temp.expect('the player of round 2 had lost in round 1', 'result A out');
insert into push_reminders (user_id, kind, round_id, sent_at)
values ('00000000-0000-0000-0000-000000000001', 'result', pg_temp.round('A', 2), now() - interval '1 day');
select pg_temp.expect('out, already said', '');

-- The tournament won: alone, once it is finished, with the points.
delete from season_resets; -- written by the migrations: the points would start today
delete from push_reminders;
delete from player_results;
update picks set player_id = pg_temp.player('A', 'P2') where round_id = pg_temp.round('A', 2);
select pg_temp.pick('A', 3, 'P3'), pg_temp.pick('A', 4, 'P4');
select pg_temp.lock('A', i, i * interval '1 hour' - interval '5 hours') from generate_series(1, 4) i;
select pg_temp.result('A', i, 'P' || i, 'won') from generate_series(1, 4) i;
update player_results set decided_at = now() - interval '4 days' where round_id <> pg_temp.round('A', 4);
select pg_temp.result('B', 1, 'P1', 'lost');
select pg_temp.expect('final won, tournament not finished yet', 'result B out');
update tournaments set status = 'finished' where name = 'A';
select pg_temp.expect('tournament won', 'result A title');
do $$
declare v record;
begin
  select * into v from claim_notifications();
  -- ATP 250: (3 + 5 + 7 + 10 for the rounds, 10 for the title) x 2
  if v.points is distinct from 70 or v.player_name <> 'P4' or jsonb_array_length(v.devices) <> 1 then
    raise exception 'tournament won: %', v;
  end if;
end $$;
select pg_temp.expect('the other result waits an hour', '');
update push_reminders set sent_at = now() - interval '1 hour';
select pg_temp.expect('an hour later', 'result B out');

-- ============ The app ============
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-000000000001"}', true),
       set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000001', true),
       set_config('request.uid', '00000000-0000-0000-0000-000000000001', true);
do $$
declare v push_devices; v_since timestamptz;
begin
  perform register_push_device(p_token => repeat('b', 64), p_environment => 'sandbox', p_language => 'fr-FR', p_time_zone => 'UTC');
  select * into v from push_devices where token = repeat('b', 64);
  if v.wants <> '{pick}' then raise exception 'the installed app: wants %', v.wants; end if;
  v_since := now() - interval '1 day';
  update push_devices set wants = '{pick,result}', since = v_since where token = repeat('b', 64);
  perform register_push_device(repeat('b', 64), 'sandbox', 'fr-FR', 'Nowhere', '{pick}');
  select * into v from push_devices where token = repeat('b', 64);
  if v.since <> v_since or v.time_zone <> 'UTC' then raise exception 'one kind less, unknown zone: %', v; end if;
  perform register_push_device(repeat('b', 64), 'sandbox', 'fr-FR', 'UTC', '{pick,result}');
  select * into v from push_devices where token = repeat('b', 64);
  if v.since <> now() then raise exception 'one kind more: the past does not count'; end if;
  if has_function_privilege('authenticated', 'due_notifications()', 'execute') or has_function_privilege('anon', 'claim_notifications()', 'execute')
    or has_function_privilege('authenticated', 'claim_notifications()', 'execute') or has_function_privilege('anon', 'notifications_open()', 'execute')
    or has_function_privilege('anon', 'register_push_device(text,text,text,text,text[])', 'execute') then
    raise exception 'rights too wide';
  end if;
end $$;

rollback;
