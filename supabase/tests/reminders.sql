-- Who gets a pick reminder, and when (migration 0025). Needs a local database with the migrations, never the live one:
--   psql postgresql://postgres:postgres@127.0.0.1:54322/postgres -v ON_ERROR_STOP=1 -f supabase/tests/reminders.sql
-- Everything is rolled back. Stops at the first wrong case. The clock can't be moved, so the phone's time zone is: zone(12) is
-- a zone where it is between 12:00 and 13:00 now.
begin;

create function pg_temp.zone(p_hour int) returns text language sql as $$
  select case when o > 0 then 'Etc/GMT-' || o when o < 0 then 'Etc/GMT+' || -o else 'Etc/GMT' end
  from (select (p_hour - extract(hour from now() at time zone 'UTC')::int + 35) % 24 - 11 as o) x;
$$;

create function pg_temp.expect(p_case text, p_due boolean) returns void language plpgsql as $$
begin
  if exists (select 1 from due_reminders() where round_id = '00000000-0000-0000-0000-0000000000a2') is distinct from p_due then
    raise exception '%: expected due = %', p_case, p_due;
  end if;
end $$;

-- What time it is on the phone, and in how long the round locks (its first match 10 minutes later).
create function pg_temp.set_clock(p_hour int, p_left interval) returns void language sql as $$
  update push_devices set time_zone = pg_temp.zone(p_hour) where token = repeat('a', 64);
  update rounds set locks_at = now() + p_left where id = '00000000-0000-0000-0000-0000000000a2';
  update matches set scheduled_at = now() + p_left + interval '10 minutes' where external_id = 'r2';
$$;

insert into auth.users (id, email) values ('00000000-0000-0000-0000-000000000001', 'reminders@test.invalid');
insert into profiles (id, username) values ('00000000-0000-0000-0000-000000000001', 'reminders-test');
insert into tournaments (id, name, tour, draw_size, status)
values ('00000000-0000-0000-0000-0000000000aa', 'Reminders', 'ATP', 4, 'live');
insert into rounds (id, tournament_id, idx, name, locks_at) values
  ('00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000aa', 1, 'Demies', now() - interval '1 day'),
  ('00000000-0000-0000-0000-0000000000a2', '00000000-0000-0000-0000-0000000000aa', 2, 'Finale', now() + interval '2 hours');
insert into players (id, tournament_id, name)
select ('00000000-0000-0000-0000-0000000000b' || n)::uuid, '00000000-0000-0000-0000-0000000000aa', 'Player ' || n
from generate_series(1, 5) n; -- player 5 is in no match: withdrawn
insert into matches (tournament_id, round_id, external_id, player1_id, player2_id) values
  ('00000000-0000-0000-0000-0000000000aa', '00000000-0000-0000-0000-0000000000a1', 'r1-1', '00000000-0000-0000-0000-0000000000b1', '00000000-0000-0000-0000-0000000000b2'),
  ('00000000-0000-0000-0000-0000000000aa', '00000000-0000-0000-0000-0000000000a1', 'r1-2', '00000000-0000-0000-0000-0000000000b3', '00000000-0000-0000-0000-0000000000b4'),
  ('00000000-0000-0000-0000-0000000000aa', '00000000-0000-0000-0000-0000000000a2', 'r2', null, null);
insert into entries (id, tournament_id, user_id)
values ('00000000-0000-0000-0000-0000000000e1', '00000000-0000-0000-0000-0000000000aa', '00000000-0000-0000-0000-000000000001');
insert into picks (entry_id, round_id, player_id)
values ('00000000-0000-0000-0000-0000000000e1', '00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000b1');
insert into push_devices (token, user_id, environment, language, time_zone)
values (repeat('a', 64), '00000000-0000-0000-0000-000000000001', 'sandbox', 'fr-FR', 'UTC');

-- When
select pg_temp.set_clock(12, '2 hours');
select pg_temp.expect('nobody is allowed by default', false);
insert into push_allowed (user_id) values ('00000000-0000-0000-0000-000000000001');
select pg_temp.expect('2 h before, at noon', true);
select pg_temp.set_clock(12, '4 hours');
select pg_temp.expect('4 h before, at noon', false);
select pg_temp.set_clock(3, '2 hours');
select pg_temp.expect('2 h before, in the night', false);
select pg_temp.set_clock(21, '13 hours'); -- locks between 10:00 and 11:00
select pg_temp.expect('the evening before a morning lock', true);
select pg_temp.set_clock(18, '16 hours');
select pg_temp.expect('the evening before, too early', false);
select pg_temp.set_clock(12, '13 hours'); -- locks between 1:00 and 2:00: 3 h before is before 23:00
select pg_temp.expect('a night lock, the day before', false);

-- Which locks
select pg_temp.set_clock(12, '2 hours');
update matches set scheduled_at = null where external_id = 'r2';
select pg_temp.expect('placeholder lock', false);
update rounds set locks_at_manual = true where idx = 2 and tournament_id = '00000000-0000-0000-0000-0000000000aa';
select pg_temp.expect('lock set by the admin', true);
update tournaments set test = true where id = '00000000-0000-0000-0000-0000000000aa';
select pg_temp.expect('test tournament', false);
update tournaments set test = false where id = '00000000-0000-0000-0000-0000000000aa';

-- Who
insert into picks (entry_id, round_id, player_id)
values ('00000000-0000-0000-0000-0000000000e1', '00000000-0000-0000-0000-0000000000a2', '00000000-0000-0000-0000-0000000000b3');
select pg_temp.expect('round picked', false);
insert into player_results (player_id, round_id, result)
values ('00000000-0000-0000-0000-0000000000b3', '00000000-0000-0000-0000-0000000000a1', 'lost');
select pg_temp.expect('queued player already out', true);
update picks set player_id = '00000000-0000-0000-0000-0000000000b5' where round_id = '00000000-0000-0000-0000-0000000000a2';
select pg_temp.expect('queued player withdrawn', true);
insert into player_results (player_id, round_id, result)
values ('00000000-0000-0000-0000-0000000000b1', '00000000-0000-0000-0000-0000000000a1', 'lost');
select pg_temp.expect('eliminated', false);
delete from player_results where player_id = '00000000-0000-0000-0000-0000000000b1';

-- Once
do $$ begin
  if (select count(*) from claim_reminders() where round_id = '00000000-0000-0000-0000-0000000000a2') <> 1 then
    raise exception 'first claim: expected one reminder';
  end if;
end $$;
select pg_temp.set_clock(12, '1 hour');
select pg_temp.expect('already sent, and the lock moved', false);

rollback;
